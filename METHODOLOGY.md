# Methodology

This document states exactly how each published number was produced, so a
third party can reproduce it or point to the step that differs. Where a
choice weakens comparability, it is named here rather than in a footnote.

## 1. Binaries

All numbers come from binaries built from one tagged commit of the private
engine repository with `cargo build --release --locked`, features
`flight-sql` only. The protected `neural` and `embed-worker` features are
**not** compiled into any distributed binary. Each release publishes:

| Binary | Role | Built from |
| --- | --- | --- |
| `morna-db` | server, inside the Linux package used by `infra/gcp/single-node/deploy.py` | engine workspace root |
| `morna-clickbench` | embedded ClickBench harness, links the engine in-process | `benchmarks/clickbench` crate |
| `drivers/go-ycsb` | pingcap/go-ycsb with the MornaDB wire-protocol binding | go-ycsb fork |

`bin/SHA256SUMS` lists the digest of each binary in `bin/` and `drivers/` and the engine commit it was
built from. Validators must run `scripts/verify-binaries.sh` and quote the
commit in any report.

## 2. ClickBench

### Dataset
Official ClickBench `hits` dataset, 100 partitioned parquet files
(`hits_0.parquet` to `hits_99.parquet`, 99,997,497 rows). See `DATASETS.md`.

### Load
`morna-clickbench copy <parquet dir> <db dir> 1000`. This is the engine's SQL
`COPY hits FROM 'hits_*.parquet'` path writing zstd tiles, with 1000 row
pages. Load time and on-disk size are recorded in `load.txt`.

### Query text
`benchmarks/clickbench/queries/mornadb.sql`: the 43 ClickBench queries in the DataFusion
dialect (ClickBench's own DataFusion text, with MornaDB's identifier quoting).
Other systems use their official ClickBench text, copied unchanged into
`benchmarks/clickbench/queries/`.

### Hot and cold
- **Hot**: each query runs three times in one process; the reported time is
  the best of runs 2 and 3. Total hot time is the sum over 43 queries.
- **Cold**: one run of each query in a fresh process after
  `echo 3 > /proc/sys/vm/drop_caches` (the harness does this when started
  with `MORNA_COLD=1` under `sudo`).
- Times are wall-clock per statement inside the harness, in `hot.jsonl` and
  `cold.jsonl` as `{"@@": n, "ms": t}` lines followed by the result rows.

### Harness is embedded, not served
`morna-clickbench` runs the SQL engine **in-process**. It does not include
network transport, authentication or result serialisation to a client. A
number from this harness is an engine number, not a served-query number.
The kit does not yet include a served ClickBench runner; see section 6.

### Machine (published run, 9 Nov 2026)
AWS `c6a.4xlarge` (16 vCPU AMD Milan, 32 GB), 500 GB gp2, Ubuntu 24.04,
ClickBench's reference machine. `machine.txt` in the result folder is the
recorded view. Engine commit `3303c23b`.

### Comparison with other systems
Competitor numbers are ClickBench's published results for the same machine
type, from its `data.generated.js` at e5d866df.

### Known gaps in the published ClickBench run
- Single run per configuration. No run-to-run variance is reported.
- Cold is one sample per query and includes the harness start-up of the
  first query.

## 3. YCSB

No YCSB run is published in this release; this section describes the kit.

### Setup
- Server: the `morna-db` Linux package installed by `deploy.py` with
  `--partitioned`, 400,000 pages, TLS on the VM's internal address, audit
  log off. Database VM `c3d-highcpu-16`, same disk as above.
- Client: `c3d-standard-8` in the same zone, running `go-ycsb` with the
  `mornawire` binding over TLS. Numbers therefore include one network hop.
- Table: a fresh schema id per run; spill schema 8.

### Workloads
Standard YCSB core workloads from `benchmarks/ycsb/workloads/`:
- Load: 1,000,000 records, 128 client threads.
- A, B, C: 200,000 operations each, 8 client threads, uniform request
  distribution, `readallfields=true`, `writeallfields=true`.
- **Every write is durable** (fsync before acknowledgement). No batching.

### Reported figures
go-ycsb's final line per operation: throughput (ops/s), p50 and p99 in
microseconds. `benchmarks/ycsb/summarize.py` reads these from the logs; nothing is
hand-copied. Latency percentiles cover successful operations only and errors
are reported separately.

### Known gaps in the published YCSB run
- Single run per workload; the first attempt at B was interrupted and
  discarded, the second is published.
- Workload B update p99 of 56.8 ms is an outlier against A's 8.7 ms and is
  not explained.
- D, E, F were not run on GCP.
- The `go-ycsb` binding speaks MornaDB's private wire protocol. The binding
  ships as a binary; its source is not public. A validator can inspect the
  traffic but not the client code.

## 4. What "flat performance" claims rest on
MornaDB's design goal is equal ops/s and p99 at any data volume. The
published GCP run is at 1M records only. The 10M-record runs exist only on a
Windows workstation. No GCP evidence for the flat-at-volume claim is
published yet; do not cite the kit for it until a 10M and 100M YCSB result
folder exists here.

## 5. Things a validator should check first
1. Binary digests match `bin/SHA256SUMS`.
2. Row count after load is 99,997,497 (ClickBench) and 1,000,000 (YCSB).
3. Answer digests from `benchmarks/clickbench/summarize.py --expected` match. A timing
   with a wrong answer is not a result.
4. `machine.txt` matches the VM shape you intended.
5. Hot total recomputed from `hot.jsonl` equals the README of the run.

## 6. ClickBench's own method

`benchmarks/clickbench/clickbench-submission/mornadb/` is a ClickBench entry in
their layout, run by their `lib/benchmark-common.sh`: single-file
`hits.parquet` load, 43 queries x 3 runs, page cache dropped and a fresh
process before every first run, results as `results/YYYYMMDD/<machine>.json`.
That is the method for any number compared with the leaderboard. Sections 2
to 5 describe our internal runs, which load the 100 partitioned files and
use our own loop. `benchmarks/clickbench/CLICKBENCH-CONFORMANCE.md` maps each
rule to both.

## 7. Open items before public release
- A served ClickBench runner over Flight SQL, so the number a customer would
  see is measured, not only the embedded one.
- Three runs per configuration with min, median and max reported.
- Same-machine competitor runs on the GCP shape (DuckDB, ClickHouse,
  PostgreSQL) using the scripts already in `benchmarks/clickbench/queries/`.
- Expected answer digests regenerated from a release binary (today's
  `benchmarks/clickbench/expected/` comes from the 4 Nov run).
- YCSB at 10M and 100M on GCP.
