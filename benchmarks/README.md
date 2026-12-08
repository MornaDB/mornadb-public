# Results

`results/` holds the raw output of every published run, one folder per run,
named `YYYY-MM-DD-<cloud>-<machine>-<mode>`. Summaries are regenerated from
these files; no number is typed by hand.

## ClickBench folder

Written by `clickbench-submission/launch-aws.sh`, which runs ClickBench's own
driver on the VM and copies its output back.

| File | Content |
| --- | --- |
| `vm-shape.txt` | CPU count, memory, disk and architecture of the VM |
| `machine.txt` | `lscpu`, memory, disk and kernel as recorded on the VM |
| `log.txt` | The driver's log: install, load, every query's timing, startup time, concurrent test |
| `run.log` | The whole run as streamed back, including the summary and `validate-results.py` |
| `result.csv` | One line per query and try: `query,try,seconds` |
| `validate.txt` | ClickBench's `validate-results.py` output for the entry |
| `results/YYYYMMDD/c6a.4xlarge.json` | The results file in ClickBench's format, as submitted |

Score a results file against ClickBench's leaderboard:

```bash
curl -fsSLO https://raw.githubusercontent.com/ClickHouse/ClickBench/dada9b6bc834d7a44e4b0b7a089ac55f384cdb97/data.generated.js
python3 benchmarks/clickbench/score.py data.generated.js c6a.4xlarge \
  benchmarks/clickbench/results/2026-12-08-aws-c6a.4xlarge-server/results/20261208/c6a.4xlarge.json
```

`score.py` prints the hot and cold score and rank, ClickBench's method:
geometric mean over the 43 queries of (10 ms + t) / (10 ms + best entry).
ClickBench's driver records timings only; it does not check result rows.

## YCSB folder

| File | Content |
| --- | --- |
| `README.md` | Human summary: machine, package version, table of ops/s and p50/p99 |
| `load.log` | go-ycsb output of the load phase |
| `<workload>-t<threads>.log` | go-ycsb output of each run phase |

Password properties are stripped from every log before it is committed
(`run-gcp.sh` does this; `scripts/scan-secrets.sh` checks). No YCSB run is
published in this release.

## Published runs

| Run | Machine | Headline | Caveats |
| --- | --- | --- | --- |
| `benchmarks/clickbench/results/2026-12-08-aws-c6a.4xlarge-server` | c6a.4xlarge, 32 GB, gp2 | hot 19.16 s (score 4.98, rank 22), cold 99.92 s (score 10.99, rank 37), 0 nulls, concurrent 0.385 QPS with 0 errors | Engine 1.0.0, server over the PostgreSQL wire protocol; one run |

Query numbers in `result.csv` count from 1 (`Q1`..`Q43`); the ClickBench
leaderboard counts from 0, so leaderboard Q32 is `Q33` here.
