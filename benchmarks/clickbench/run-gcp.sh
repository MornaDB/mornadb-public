#!/usr/bin/env bash
# ClickBench 100M on the database VM, as the published runs do: load, then
# the 43 queries hot (three runs each, best of the last two) and cold (one
# run after dropping the OS file cache). Reads the dataset and harness from
# the run's bucket (bench/upload.sh), works on the data disk, and leaves the
# results in ~/clickbench-results for `gcloud compute scp` back.
# Run on the database VM before the server is installed (nothing else
# running): sudo needed only to drop the page cache.
# Usage: bash clickbench.sh gs://BUCKET
set -euo pipefail
bucket=$1
work=/mnt/disks/mornadb/clickbench
out=$HOME/clickbench-results
test -f /var/lib/mornadb-bootstrap/ready || { echo "data disk not mounted yet"; exit 1; }
sudo mkdir -p "$work" && sudo chown "$(id -u):$(id -g)" "$work"
mkdir -p "$work/data" "$out"
{ echo "machine: $(curl -s -H Metadata-Flavor:Google http://metadata.google.internal/computeMetadata/v1/instance/machine-type | sed 's#.*/##')"
  lscpu | grep -E '^(Model name|CPU\(s\)|Thread|Core)'; free -g | head -2; df -h "$work" | tail -1; uname -r; } | tee "$out/machine.txt"
echo "== dataset from $bucket"
s=$(date +%s.%N)
gcloud storage cp "$bucket/clickbench/data/hits_*.parquet" "$work/data/"
gcloud storage cp "$bucket/tools/morna-clickbench" "$bucket/tools/morna-queries.sql" "$work/"
chmod +x "$work/morna-clickbench"
echo "dataset copy $(awk -v a="$s" -v b="$(date +%s.%N)" 'BEGIN{printf "%.0f", b-a}') s" | tee -a "$out/machine.txt"
cp "$work/morna-queries.sql" "$out/"
echo "== load"
rm -rf "$work/db"
"$work/morna-clickbench" copy "$work/data" "$work/db" 1000 2>&1 | tee "$out/load.txt" | grep -E '^copy'
du -sb "$work/db" | tee -a "$out/load.txt"
echo "== hot"
"$work/morna-clickbench" queries "$work/db" "$work/morna-queries.sql" > "$out/hot.jsonl" 2> "$out/hot.err"
echo "== cold"
# shellcheck disable=SC2024 # the output files belong to the calling user, not root
sudo MORNA_COLD=1 "$work/morna-clickbench" queries "$work/db" "$work/morna-queries.sql" > "$out/cold.jsonl" 2> "$out/cold.err"
python3 - "$out" <<'PY'
import json, sys
def total(name):
    t = n = e = 0
    for line in open(f"{sys.argv[1]}/{name}.jsonl"):
        o = json.loads(line)
        if "@@" in o: t += o["ms"] / 1000; n += 1
        if "@@error" in o: e += 1
    return t, n, e
for name in ("hot", "cold"):
    t, n, e = total(name)
    print(f"{name}: {t:.2f} s over {n} queries, {e} errors")
PY
echo "results in $out"
