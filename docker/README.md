# ClickBench entry in Docker

This folder runs MornaDB's ClickBench entry
([`benchmarks/clickbench/clickbench-submission/mornadb`](../benchmarks/clickbench/clickbench-submission/mornadb))
in a container on your own machine. It uses the same scripts and ClickBench's
own driver, so you can check the published results on your own hardware.
The image:

- is based on Ubuntu 24.04, as on the AWS c6a.4xlarge runs;
- installs the release binary named in [`VERSION`](../VERSION) and refuses to
  build or run if its SHA-256 differs from `VERSION` and
  [`bin/SHA256SUMS`](../bin/SHA256SUMS);
- takes ClickBench's `lib/benchmark-common.sh` and
  `lib/download-hits-parquet-single` from the ClickBench commit of the
  published run (`155be680`), checked against fixed SHA-256 digests;
- runs `./benchmark.sh`: download `hits.parquet`, load it, measure the
  startup time, run the 43 queries 3 times each (restart and dropped page
  cache before each query's first try), report the data size and run the
  concurrent-QPS test; then `./make-json.sh` writes the results JSON.

It is for `linux/amd64` only. The binary is a Linux x86-64 build for
x86-64-v3, so the CPU needs AVX2. ARM hosts (Apple silicon, Graviton) are not
supported, and running under emulation is not tested.

## What it needs

For the full dataset (100M rows):

| Resource | Need |
| --- | --- |
| CPU | x86-64 with AVX2. The published runs used 16 vCPUs (c6a.4xlarge). |
| Memory | 30 GB available to Docker is recommended. On Docker Desktop, set the VM's memory limit to 32 GB or more (Settings → Resources). |
| Disk | About 30 GB free in Docker's storage: `hits.parquet` is about 14 GB (14,779,976,446 bytes) and the loaded database about 13 GB. Plus 1 GB for the image. |
| Network | One 14 GB download on the first run. |
| Time | On a c6a.4xlarge the whole published run took about 26 minutes (1,541 s): 4.5 min load, 10 min concurrent test, and the rest the download, the startup test and the 43 × 3 queries with a restart before each query. Your download speed and disk change this a lot. |

**Docker on macOS or Windows** runs Linux in a virtual machine. File I/O,
`drop_caches` and CPU scheduling go through that VM, so the numbers include
virtualisation overhead and are not comparable to the c6a.4xlarge results.
Docker on a Linux host avoids the VM but still differs from the reference
machine (CPU, disk, kernel). Use the container to check that the entry runs
and that the results look reasonable, not to produce leaderboard numbers.
The published method is a fresh c6a.4xlarge; see
[`DEVELOPING.md`](../DEVELOPING.md#running-the-clickbench-entry).

## Commands

Run everything from the repository root.

Build the image (downloads the binary from the URL in `VERSION` and checks
its digest):

```bash
docker compose -f docker/compose.yml build
```

Check the CPU and the binary, without running anything else:

```bash
docker compose -f docker/compose.yml run --rm clickbench verify
```

Run the full benchmark (100M rows):

```bash
docker compose -f docker/compose.yml run --rm clickbench full
```

Rerun only the queries against the data the last full run loaded (no
download, no load; writes `result.csv` and `log.txt`, no results JSON
because there is no load time):

```bash
docker compose -f docker/compose.yml run --rm clickbench queries
```

A short smoke test on a 1M-row sample (the first partition of the
partitioned dataset, about 120 MB) in its own folder of the volume. It runs
the same flow; the concurrent test is off:

```bash
docker compose -f docker/compose.yml run --rm clickbench smoke
```

The smoke log shows `bench: data-size after load is ... (<5 GB)` and
"treating this as a partial load": the driver's guard against a load cut
short, which a 1M-row sample always trips. It does not stop the run.

A shell inside the prepared container, for debugging:

```bash
docker compose -f docker/compose.yml run --rm clickbench shell
```

Settings, passed as environment variables to `docker compose`:

| Variable | Default | Effect |
| --- | --- | --- |
| `MACHINE` | `docker` | Name used for the results file, `results/<YYYYMMDD>/<MACHINE>.json`. |
| `RESULTS_DIR` | `docker/results` | Host folder the results are copied to. |
| `BENCH_CONCURRENT_DURATION` | driver default, 600 s | Length of the concurrent-QPS test; `0` skips it. |

For example: `MACHINE=my-workstation BENCH_CONCURRENT_DURATION=0 docker compose -f docker/compose.yml run --rm clickbench full`.
The smoke test also takes `SAMPLE_URL` (`-e SAMPLE_URL=...`), any URL `curl`
can read, including `file://` for a file you mount into the container.

The container runs privileged (`privileged: true` in `compose.yml`) because
ClickBench drops the kernel page cache before each query's first try by
writing to `/proc/sys/vm/drop_caches`. Without it the run stops at once with
an error rather than report warm numbers as cold. On Docker Desktop this
drops the cache of Docker's VM, not of your host.

The image uses no published ports; the server listens on the container's
loopback interface only.

## Where things are kept

- The named volume `mornadb-clickbench_bench` holds `hits.parquet` and the
  loaded database (`/bench/full`) and the smoke sample and its database
  (`/bench/smoke`). A second full run does not download the dataset again
  (`wget --continue` finds it complete), but loads it again, as ClickBench
  does. Use `queries` to rerun the queries without a load.
- Each run copies its output to `docker/results/<UTC time>-<mode>/`:

| File | Content |
| --- | --- |
| `log.txt` | The driver's log: `Load time:`, `Startup time:`, one `[t1,t2,t3],` line per query, `Data size:`, `Concurrent QPS:` |
| `result.csv` | `<query>,<try>,<seconds>`, 43 × 3 lines; `null` for a failed try |
| `results/<YYYYMMDD>/<MACHINE>.json` | The ClickBench results JSON (`full` and `smoke`) |
| `machine.txt` | CPU, memory, disk, kernel and the container's CPU and memory limits |
| `server.log` | The server's own log |
| `VERSION` | The release the run used |

## Reading and comparing the results

`make-json.sh` prints the cold sum (first tries) and the hot sum (best of
tries 2 and 3) at the end of the run. Each line of `log.txt` such as
`[0.104,0.002,0.002],` is one query, in the order of
[`queries.sql`](../benchmarks/clickbench/clickbench-submission/mornadb/queries.sql).

To compare with the published c6a.4xlarge results, score both against
ClickBench's leaderboard with [`benchmarks/clickbench/score.py`](../benchmarks/clickbench/score.py).
It computes ClickBench's score (geometric mean over the 43 queries of
(10 ms + t) / (10 ms + best entry)) for the leaderboard entries of one
machine type plus the JSON files you give it:

```bash
curl -fsSLO https://raw.githubusercontent.com/ClickHouse/ClickBench/dada9b6bc834d7a44e4b0b7a089ac55f384cdb97/data.generated.js
python3 benchmarks/clickbench/score.py data.generated.js c6a.4xlarge \
  benchmarks/clickbench/clickbench-submission/mornadb/results/20261208/c6a.4xlarge.json \
  docker/results/<run>/results/<YYYYMMDD>/docker.json
```

Your file is scored as if it ran on a c6a.4xlarge; read the result as "how
far from the published run", not as a rank. Per query, put the two
`result` arrays side by side:

```bash
python3 - benchmarks/clickbench/clickbench-submission/mornadb/results/20261208/c6a.4xlarge.json docker/results/<run>/results/<YYYYMMDD>/docker.json <<'PY'
import json, sys
a, b = (json.load(open(p))["result"] for p in sys.argv[1:3])
hot = lambda r: min(t for t in r[1:] if t is not None) if any(t is not None for t in r[1:]) else None
for i, (x, y) in enumerate(zip(a, b), 1):
    print(f"Q{i:<3} cold {x[0]!s:>9} {y[0]!s:>9}   hot {hot(x)!s:>9} {hot(y)!s:>9}")
PY
```

A query that fails shows `null`. A failed query, a different row count after
the load (99,997,497 rows) or an error in `server.log` is worth a
[reproduction report](../CONTRIBUTING.md#reporting-a-reproduction-problem);
timings on a different machine are not.

## Cleaning up

Remove the containers and the volume (the dataset and the loaded database):

```bash
docker compose -f docker/compose.yml down -v
```

Remove the image:

```bash
docker image rm mornadb-clickbench:local
```

Docker's build cache keeps the downloaded layers until you prune it:

```bash
docker builder prune
```

On Docker Desktop, deleting volumes and images does not shrink the VM's
disk file. Shrink it from Docker Desktop (Troubleshoot → Clean / Purge
data), or with your platform's disk compaction for the VM disk.

`docker/results/` stays on your disk until you delete it.

## Troubleshooting

**The build stops with "morna-db digest does not match VERSION; refusing to
build".** The downloaded file is not the release named in `VERSION`: a
partial or changed download, a proxy that rewrote it, or a `VERSION` edited
by hand. Do not work around the check. Pull the current repository and build
again with `--no-cache`. If it still fails, report it with the
[security policy](../SECURITY.md) if you suspect tampering, otherwise as a
reproduction problem. The same check runs every time the container starts
("refusing to run").

**The build fails to download the binary (HTTP 404 or similar).** The URL in
`VERSION` is not reachable from your network. If you have the binary from
another source, put it in a folder and build with
`docker build --platform linux/amd64 -f docker/Dockerfile --build-context local-binary=/that/folder -t mornadb-clickbench:local .`;
its digest is still checked.

**"this CPU has no AVX2".** The binary needs x86-64-v3. Use a machine with
AVX2 (Intel Haswell or AMD Excavator and later).

**"cannot write /proc/sys/vm/drop_caches".** The container is not
privileged. Use `docker compose` with the provided `compose.yml`, or add
`--privileged` to `docker run`.

**The load or a query is killed, or the log shows `null` for many
queries (out of memory).** Docker's memory limit is too low. Check
`machine.txt` (`memory.max`) and `free -g`. On Docker Desktop raise the VM
memory to 32 GB or more; on Linux remove any `--memory` limit. ClickBench's
own VMs also add a 16 GB swap file; Docker Desktop's VM has its own swap
setting. Try `smoke` first to confirm everything else works.

**"port is already in use" or `./check` never succeeds.** The server listens
on ports 5433 (PostgreSQL) and 50051 (Flight SQL) inside the container
only, so host programs cannot clash with it unless you changed `compose.yml`
to use `network_mode: host` or published ports; undo that, or stop the host
program using the port. A server left over from an interrupted run in the
same container is not possible (each run is a new container), and a stale
`morna-db.pid` in the volume is removed at start. `server.log` in the results
folder shows why the server did not start.

**The first tries (cold) are very slow, or the load takes much longer than
5 minutes.** Cold runs read the whole working set from disk, so they track
disk speed. Docker Desktop's VM disk on a laptop SSD, a network volume or a
spinning disk can be several times slower than the gp2 volume of the
reference machine. Check that the volume is on a local SSD and that nothing
else is using the disk; compare `Load time` with the published 272.5 s to see
how far your disk is from the reference.

**The run stopped part way.** The partial `log.txt`, `result.csv` and
`server.log` are still copied to `docker/results/`. Start the mode again: the
dataset in the volume is reused.
