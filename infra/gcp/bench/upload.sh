#!/usr/bin/env bash
# Run on the operator's computer after the bucket exists (terraform apply of
# the bucket) and before the VMs: puts everything the benchmarks need in the
# run's private bucket, so VM time is spent only on the runs. Binaries only,
# never source.
#   CLICKBENCH_DATA  folder of hits_0..99.parquet (100M rows, ~14 GB)
#   HARNESS          Linux morna-clickbench built from the deployed commit
#   YCSB             go-ycsb folder (bin/go-ycsb-tls, workloads/)
#   BUCKET           optional, the bucket's name
# Usage: CLICKBENCH_DATA=... HARNESS=... YCSB=... bash bench/upload.sh
set -euo pipefail
cd "$(dirname "$0")/../single-node"
# BUCKET: its name, when the bucket alone was applied (no outputs yet).
bucket=gs://${BUCKET:-$(terraform output -json deployment | python -c 'import json,sys; print(json.load(sys.stdin)["dataset"])')}
n=$(ls "$CLICKBENCH_DATA"/hits_*.parquet | wc -l)
[ "$n" = 100 ] || { echo "expected 100 hits_N.parquet files in $CLICKBENCH_DATA, found $n"; exit 1; }
grep -q 'ELF 64-bit' < <(file -b "$HARNESS" 2>/dev/null) || grep -q 'ELF' < <(head -c 4 "$HARNESS") || { echo "HARNESS is not a Linux binary"; exit 1; }
echo "uploading to $bucket"
gcloud storage cp "$CLICKBENCH_DATA"/hits_*.parquet "$bucket/clickbench/data/"
gcloud storage cp "$HARNESS" "$bucket/tools/morna-clickbench"
gcloud storage cp ../../../benchmarks/clickbench/queries/mornadb.sql "$bucket/tools/morna-queries.sql"
gcloud storage cp bench/clickbench.sh "$bucket/tools/clickbench.sh"
gcloud storage cp "$YCSB/bin/go-ycsb-tls" "$bucket/tools/go-ycsb"
gcloud storage cp -r "$YCSB/workloads" "$bucket/tools/"
gcloud storage ls -l "$bucket/tools/**" | tail -n 3
gcloud storage du -s "$bucket"
