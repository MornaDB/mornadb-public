# ClickBench conformance

How MornaDB's ClickBench entry (`clickbench-submission/mornadb/`, system
"MornaDB (server)") follows the rules in ClickBench's README, read at commit
155be680 (8 Dec 2026), the commit the published round ran on. ClickBench's
own driver, `lib/benchmark-common.sh`, runs the entry unchanged. We wrote the
files in the entry folder: the scripts the driver calls (`install`, `start`,
`stop`, `check`, `wait_stopped`, `load`, `query`, `data-size`), `create.sql`,
`queries.sql`, `template.json`, `make-json.sh`, and `benchmark.sh`, which
only sets the driver's documented variables and calls it.

| Rule | ClickBench says | The entry |
|---|---|---|
| Machine | c6a.4xlarge, 500 GB gp2, Ubuntu 24.04 | `run-on-vm.sh` assumes exactly that; the machine is recorded in `machine.txt` |
| Install | Any reasonable way; automated for cloud-init | `./install` downloads the stripped `morna-db` release binary, always checks its SHA-256, installs `psql` and creates one standalone database (one node) |
| Dataset | One of the published files, loaded **as a single file** | `download-hits-parquet-single` fetches `hits.parquet`; `./load` sends one `COPY hits FROM 'hits.parquet'` through `psql`. The input is not split |
| Decompress before timing | Parquet may be loaded as is | As is |
| Load | No cool-down, no OPTIMIZE / VACUUM | The `COPY` returns once its rows are durable in the write-ahead log, then `sync`; nothing else runs before the queries |
| Load time | `Load time: <s>` from the driver | The driver's |
| Data size | Bytes on disk including indexes and logs | `./data-size`: the whole data directory, including the write-ahead log |
| Schema | `create.sql`, one primary key allowed, no other manual indexes | The dataset's own columns and types; no primary key, no indexes, no sort key, no projections |
| Queries | 43 queries, one per line | ClickBench's DataFusion text. Eight queries cast `EventDate` (the parquet's day number) to DATE or `EventTime` (epoch seconds) to a timestamp, the adaptation the DataFusion entry makes in its view |
| Runs | 3 per query; first run cold | `BENCH_RESTARTABLE=yes`: the driver restarts the server and drops the page cache before run 1; runs 2 and 3 are hot |
| Caching | No result cache; buffer pools fine | No result cache exists |
| Output suppression | Results must be returned to the client | Every row is returned to `psql` and printed to stdout |
| Timing scope | The `./query` contract: fractional seconds on stderr | `psql`'s `\timing`: client time from sending the statement to the last row; a new connection per query |
| Startup time | Measured by the driver for daemons | The driver's (`Startup time:`) |
| Concurrent QPS | Daemons run it; single-process engines set duration 0 | Run, with the driver's defaults: 10 connections for 600 s |
| Results file | `results/YYYYMMDD/<machine>.json`, fields per `template.json` | `make-json.sh` builds it from the driver's `result.csv` and log; validated with `validate-results.py` |
| Category | `template.json` names one; a new system starts as `enthusiast` | `enthusiast` |
| Tags | Only tags already in use | `Rust`, `column-oriented`, `PostgreSQL compatible` (all in use); `proprietary: yes` |
| Tuning | Defaults; document any change | No performance settings changed; `tuned: no`. One change is declared below: `./start` lifts the server's default result-size limits (`--max-result-rows none --max-result-bytes none`) so every row reaches the client |

## Known deviations to declare in the PR

- **Proprietary binary.** The engine source is private; the server is a
  stripped release binary. Its terms: Licensed only for benchmark validation; not for production use. Copyright (c) 2026 Morna Digital Services, LLC (A Michigan Registered Company). All rights reserved.
  The scripts in the entry folder are Apache-2.0.
- **Dialect casts** in eight queries, as described above.
- **Result-size limits lifted.** By default the server caps how many rows and
  bytes one statement returns. `./start` turns those caps off so every
  query returns its full result to `psql`, as ClickBench requires. It changes
  no performance setting.

## Still open before a public PR

- The binary must be uploaded to the public release the URL in `./install`
  names, with the SHA-256 it checks.
