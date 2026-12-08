# MornaDB benchmark report

Draft for the first public release. Every number below is regenerated from
the raw files in `benchmarks/clickbench/results/` and ClickBench's published
results; the method is in [METHODOLOGY.md](METHODOLOGY.md). Caveats are part
of the result, not an appendix.

Every number here comes from MornaDB 0.1.0, the release in
[`VERSION`](VERSION). Its binary and
SHA-256 are listed in [`bin/SHA256SUMS`](bin/SHA256SUMS).

## 1. ClickBench, 100M rows, single node

The entry "MornaDB (server)" in
`benchmarks/clickbench/clickbench-submission/mornadb/`, run by ClickBench's
own driver (`lib/benchmark-common.sh`, unchanged) on its reference machine,
`c6a.4xlarge` (16 vCPU AMD EPYC 7R13, 32 GB, 500 GB gp2, Ubuntu 24.04).
`morna-db` is installed as one standalone database and queried with `psql`
over the PostgreSQL wire protocol, a new connection per query. The data is
the single file `hits.parquet`, loaded with one `COPY`. Each query runs three
times; the driver restarts the server and drops the page cache before the
first. Then the driver's concurrent test: 10 connections for 600 s.

Raw output: `benchmarks/clickbench/results/2026-12-08-aws-c6a.4xlarge-server/`.
Results file: `benchmarks/clickbench/clickbench-submission/mornadb/results/20261208/c6a.4xlarge.json`.

Score is ClickBench's: geometric mean over the 43 queries of
(10 ms + t) / (10 ms + best entry), hot = the faster of runs 2 and 3, cold =
run 1. `benchmarks/clickbench/score.py` computes it against ClickBench's
`data.generated.js` at dada9b6b (194 entries on c6a.4xlarge).

| c6a.4xlarge, 194 leaderboard entries | MornaDB (server) | ClickHouse | CedarDB | Rayforce | DuckDB |
|---|---:|---:|---:|---:|---:|
| Hot score (rank) | **4.98 (22)** | 2.70 (6) | 2.93 (7) | 2.02 (5) | 7.94 (39) |
| Cold score (rank) | **10.99 (37)** | 12.00 (39) | 4.48 (9) | 2.56 (3) | 9.74 (23) |
| Hot sum, 43 queries | 19.16 s | 9.51 s | 20.89 s | 7.37 s | 25.35 s |
| Cold sum | 99.92 s | 70.66 s | 58.77 s | 29.82 s | 115.08 s |
| Load | 271.0 s | 164 s | 112 s | 137 s | 111 s |
| Data size | 12.57 GB | 9.42 GB | 7.89 GB | 20.94 GB | 20.45 GB |

Ranks count the published entries plus this one. Competitor columns are each
system's latest c6a.4xlarge entry in that file (ClickHouse 2026-12-07,
CedarDB 2026-11-10, Rayforce 2026-11-06, DuckDB 2026-11-12).

| Also from this run | |
|---|---:|
| Startup time | 2.82 s |
| Concurrent QPS (10 connections, 600 s) | 0.385 |
| Concurrent error ratio | 0.000 |
| Failed queries | 0 of 43 |

Most of the cold sum is eight queries that each take 6 to 13 s cold: Q21 to
Q24, Q28, Q29, Q34 and Q35. Their hot times are 0.1 to 2.1 s.

### Caveats
- One ClickBench run of three tries per query. No variance is reported.
- ClickBench's driver times each query with `psql`'s `\timing` and does not
  check result rows, as for every entry on the leaderboard.
- Competitor numbers are ClickBench's published results, not re-run here.

## 2. Not measured here
- YCSB. No YCSB run of this release is published.
- Multi-node ClickBench or YCSB.
- Any workload under failure injection. Consistency testing (Maelstrom,
  Jepsen-style) exists in the private repository and is not part of this
  release.

## 3. How to validate this report
1. `scripts/verify-binaries.sh`.
2. Reproduce the run with
   `benchmarks/clickbench/clickbench-submission/launch-aws.sh` (ClickBench's
   own driver on a fresh c6a.4xlarge).
3. Score your results file with `benchmarks/clickbench/score.py` and compare
   it with the tables above; send the whole output folder. The gate's
   tolerance: ClickBench hot total within 10%, on the same machine shape.
