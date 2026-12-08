#!/usr/bin/env bash
# Entry point of the mornadb-clickbench image. Runs the ClickBench entry in
# benchmarks/clickbench/clickbench-submission/mornadb with ClickBench's own
# driver (lib/benchmark-common.sh at the commit of the published run).
#
#   full     (default) ./benchmark.sh end to end: download hits.parquet
#            (kept in the volume; a rerun does not download it again), a
#            fresh load, startup time, 43 queries x 3 tries, data size and
#            the concurrent-QPS test; then make-json.sh.
#   queries  43 queries x 3 tries against the data the last full run loaded,
#            without downloading or loading again. Writes result.csv only:
#            there is no load time, so no results JSON.
#   smoke    the full flow on a small sample (SAMPLE_URL, default the first
#            1M-row partition, about 120 MB) in a separate folder of the
#            volume; the concurrent test is off unless
#            BENCH_CONCURRENT_DURATION is set.
#   verify   only check the CPU and the binary's digest, then exit.
#   shell    a bash shell with everything prepared.
#
# Every mode first checks that the CPU has AVX2 and that the installed
# binary's SHA-256 is the one in VERSION, and refuses to run otherwise.
# Results are copied to /results/<UTC time>-<mode>/.
set -euo pipefail

mode=${1:-full}
image=/opt/mornadb
MACHINE=${MACHINE:-docker}
SAMPLE_URL=${SAMPLE_URL:-https://datasets.clickhouse.com/hits_compatible/athena_partitioned/hits_0.parquet}

die() { echo "error: $*" >&2; exit 1; }

# shellcheck source=../VERSION
. "$image/VERSION"

check_binary() {
    grep -qw avx2 /proc/cpuinfo || die "this CPU has no AVX2; the morna-db build needs x86-64-v3"
    local listed actual
    listed=$(awk '$2 == "morna-db" {print $1}' "$image/SHA256SUMS")
    [ "$listed" = "$MORNA_DB_SHA256" ] || die "VERSION and SHA256SUMS name different digests"
    actual=$(sha256sum "$image/morna-db" | cut -d' ' -f1)
    [ "$actual" = "$MORNA_DB_SHA256" ] || die "morna-db digest $actual does not match VERSION ($MORNA_DB_SHA256); refusing to run"
    echo "morna-db $MORNA_RELEASE ($("$image/morna-db" --version)), sha256 $actual: verified"
}

check_drop_caches() {
    [ -w /proc/sys/vm/drop_caches ] || die "cannot write /proc/sys/vm/drop_caches. ClickBench drops the page cache before each query's first try; run the container with --privileged (compose.yml sets privileged: true)"
}

# Prepare a work folder in the volume: ClickBench's lib/ and the entry's
# scripts from the image (refreshed every run), keeping hits.parquet and the
# loaded data. The binary is reinstalled from the image by ./install.
prepare() {
    local work=$1
    mkdir -p "$work/lib" "$work/mornadb"
    cp /opt/clickbench/lib/* "$work/lib/"
    cp -R /opt/clickbench/mornadb/. "$work/mornadb/"
    chmod +x "$work/lib/"* "$work"/mornadb/{benchmark.sh,install,start,stop,check,load,query,data-size,wait_stopped,make-json.sh}
    cd "$work/mornadb"
    # A server pid left by an interrupted run belongs to an old container.
    rm -f morna-db morna-db.pid
    [ ! -f server.log ] || mv server.log server.log.previous
    # ./install copies the verified binary from the image and checks it again.
    export MORNA_DB_URL="file://$image/morna-db"
    export MORNA_DB_SHA256
}

machine_txt() {
    {
        echo "machine: $MACHINE (Docker)"
        lscpu | grep -E '^(Model name|CPU\(s\)|Thread|Core)' || true
        free -g | head -2
        df -h . | tail -1
        uname -r
        echo "cgroup cpu.max: $(cat /sys/fs/cgroup/cpu.max 2>/dev/null || echo n/a)"
        echo "cgroup memory.max: $(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo n/a)"
    } > machine.txt
    cat machine.txt
}

save_results() {
    local out
    out=/results/$(date -u +%Y%m%dT%H%M%SZ)-$mode
    mkdir -p "$out"
    for f in log.txt result.csv machine.txt server.log; do
        [ ! -f "$f" ] || cp "$f" "$out/"
    done
    [ ! -d results ] || cp -R results "$out/"
    cp "$image/VERSION" "$out/VERSION"
    echo "results in $out (the folder you mounted at /results)"
}

case "$mode" in
    verify)
        check_binary
        ;;
    shell)
        check_binary
        prepare /bench/full
        exec bash
        ;;
    full)
        check_binary
        check_drop_caches
        prepare /bench/full
        rm -rf morna-data results result.csv log.txt
        machine_txt
        SECONDS=0
        ./benchmark.sh 2>&1 | tee log.txt || { save_results; die "benchmark.sh failed; partial output saved"; }
        echo "Total time: $SECONDS" | tee -a log.txt
        ./make-json.sh "$MACHINE" log.txt
        touch .loaded
        save_results
        ;;
    queries)
        check_binary
        check_drop_caches
        prepare /bench/full
        [ -f .loaded ] && [ -f morna-data/morna.conf ] || die "no loaded data in the volume; run the full mode first"
        rm -f result.csv log.txt
        machine_txt
        export BENCH_DOWNLOAD_SCRIPT="" BENCH_RESTARTABLE=yes BENCH_DURABLE=yes
        # shellcheck source=/dev/null
        . ../lib/benchmark-common.sh
        {
            bench_install
            bench_start
            : > result.csv
            n=1
            while IFS= read -r q || [ -n "$q" ]; do
                [ -z "$q" ] && continue
                bench_run_query "$q" "$n"
                n=$((n + 1))
            done < "$BENCH_QUERIES_FILE"
            echo -n "Data size: "
            ./data-size
            bench_stop || true
        } 2>&1 | tee log.txt || { save_results; die "the query run failed; partial output saved"; }
        save_results
        ;;
    smoke)
        check_binary
        check_drop_caches
        prepare /bench/smoke
        if [ ! -f hits.parquet ]; then
            echo "downloading the sample $SAMPLE_URL"
            curl -fsSL --retry 3 -o hits.parquet.part "$SAMPLE_URL"
            mv hits.parquet.part hits.parquet
        fi
        rm -rf morna-data results result.csv log.txt
        machine_txt
        export BENCH_DOWNLOAD_SCRIPT="" BENCH_RESTARTABLE=yes BENCH_DURABLE=yes
        export BENCH_CONCURRENT_DURATION="${BENCH_CONCURRENT_DURATION:-0}"
        export BENCH_STARTUP_TRIES="${BENCH_STARTUP_TRIES:-1}"
        # shellcheck source=/dev/null
        . ../lib/benchmark-common.sh
        bench_main 2>&1 | tee log.txt || { save_results; die "the smoke run failed; partial output saved"; }
        ./make-json.sh "$MACHINE-smoke" log.txt
        save_results
        ;;
    *)
        die "unknown mode '$mode' (full, queries, smoke, verify, shell)"
        ;;
esac
