#!/usr/bin/env bash
# ClickBench 100M on this machine, the same steps as the published GCP run
# (run-gcp.sh) without the cloud: record the machine, load, run the 43
# queries hot (three runs each inside one process, best of the last two is
# reported by summarize.py) and cold (one run after dropping the OS page
# cache; needs sudo, skipped with COLD=0).
#   BIN   morna-clickbench from ../../bin (verify it first)
#   DATA  folder holding hits_0..99.parquet (see ../../DATASETS.md)
#   DB    where the loaded database goes (default <out>/db; needs ~17 GB)
#   PAGES row pages for the load (default 1000, as published)
# Usage: BIN=... DATA=... benchmarks/clickbench/run-local.sh <out folder>
set -euo pipefail
out=${1:?usage: BIN=... DATA=... run-local.sh <out folder>}
here=$(cd "$(dirname "$0")" && pwd)
BIN=${BIN:-$here/../../bin/morna-clickbench}
DATA=${DATA:?set DATA to the folder of hits_*.parquet}
PAGES=${PAGES:-1000}
COLD=${COLD:-1}
mkdir -p "$out"
out=$(cd "$out" && pwd)
DB=${DB:-$out/db}
queries=$here/queries/mornadb.sql

n=$(ls "$DATA"/hits_*.parquet 2>/dev/null | wc -l)
[ "$n" -gt 0 ] || { echo "no hits_*.parquet in $DATA"; exit 1; }
[ "$n" = 100 ] || echo "WARNING: $n parquet files, the published run used 100 (99,997,497 rows)"
grep -q ELF < <(head -c 4 "$BIN") || { echo "$BIN is not a Linux binary"; exit 1; }

{ echo "machine: local"
  echo "binary sha256: $(sha256sum "$BIN" | cut -d' ' -f1)"
  lscpu | grep -E '^(Model name|CPU\(s\)|Thread|Core)'; free -g | head -2; df -h "$out" | tail -1; uname -r
  echo "parquet files: $n"; (cd "$DATA" && sha256sum hits_*.parquet) > "$out/hits.sha256"
} | tee "$out/machine.txt"
cp "$queries" "$out/morna-queries.sql"

echo "== load"
rm -rf "$DB"
"$BIN" copy "$DATA" "$DB" "$PAGES" 2>&1 | tee "$out/load.txt" | grep -E '^copy' || true
du -sb "$DB" | tee -a "$out/load.txt"

echo "== hot"
"$BIN" queries "$DB" "$queries" > "$out/hot.jsonl" 2> "$out/hot.err"

if [ "$COLD" = 1 ]; then
  echo "== cold (drops the page cache; sudo)"
  # shellcheck disable=SC2024 # the output files belong to the calling user, not root
  sudo MORNA_COLD=1 "$BIN" queries "$DB" "$queries" > "$out/cold.jsonl" 2> "$out/cold.err"
else
  echo "== cold skipped (COLD=0)"
fi

python3 "$here/summarize.py" "$out" ${EXPECTED:+--expected "$EXPECTED"} || true
echo "results in $out  (the loaded database is in $DB; delete it when done)"
