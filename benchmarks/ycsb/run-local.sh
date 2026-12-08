#!/usr/bin/env bash
# YCSB a, b, c at 1M records on this machine, with the settings of the
# published GCP run: install a partitioned server, load with 128 threads,
# each workload with 8 threads and 200,000 operations, every write durable.
# Server and client both run here over loopback without TLS, so numbers are
# comparable in shape but not identical to the GCP run (which added a network
# hop and TLS). The admin password is generated for the run and passed to
# both sides through files, never on a command line.
#   BIN        morna-db from ../../bin (verify it first)
#   YCSB       go-ycsb from ../../drivers
#   DATA_DIR   where the server's data goes (default <out>/data)
#   RECORDS, OPS, THREADS, WORKLOADS, PAGES  as the published run by default
# Usage: BIN=... YCSB=... benchmarks/ycsb/run-local.sh <out folder>
set -euo pipefail
out=${1:?usage: BIN=... YCSB=... run-local.sh <out folder>}
here=$(cd "$(dirname "$0")" && pwd)
BIN=${BIN:-$here/../../bin/morna-db}
YCSB=${YCSB:-$here/../../drivers/go-ycsb}
RECORDS=${RECORDS:-1000000}
OPS=${OPS:-200000}
THREADS=${THREADS:-8}
LOAD_THREADS=${LOAD_THREADS:-128}
WORKLOADS=${WORKLOADS:-a b c}
PAGES=${PAGES:-400000}
API_PORT=${API_PORT:-7444}
WIRE_PORT=${WIRE_PORT:-7446}
SQL_PORT=${SQL_PORT:-7443}
mkdir -p "$out"
out=$(cd "$out" && pwd)
DATA_DIR=${DATA_DIR:-$out/data}

for f in "$BIN" "$YCSB"; do grep -q ELF < <(head -c 4 "$f") || { echo "$f is not a Linux binary"; exit 1; }; done
{ echo "machine: local"
  echo "morna-db sha256: $(sha256sum "$BIN" | cut -d' ' -f1)"
  echo "go-ycsb sha256:  $(sha256sum "$YCSB" | cut -d' ' -f1)"
  lscpu | grep -E '^(Model name|CPU\(s\)|Thread|Core)'; free -g | head -2; df -h "$out" | tail -1; uname -r
} | tee "$out/machine.txt"

pw=$(mktemp); chmod 600 "$pw"
head -c 24 /dev/urandom | base64 | tr -d '/+=' > "$pw"
props=$(mktemp); chmod 600 "$props"
server_pid=
cleanup() {
  [ -n "$server_pid" ] && kill "$server_pid" 2>/dev/null && wait "$server_pid" 2>/dev/null || true
  rm -f "$pw" "$props"
}
trap cleanup EXIT

echo "== install"
rm -rf "$DATA_DIR"
"$BIN" install --data-dir "$DATA_DIR/db" --listen 127.0.0.1 --port "$SQL_PORT" --username operator --partitioned \
  --password-file "$pw" --pages "$PAGES" > "$out/install.log" 2>&1
echo "== serve"
"$BIN" serve --data-dir "$DATA_DIR/db" --api-port "$API_PORT" --wire-port "$WIRE_PORT" --audit-log off \
  --schema 2:media:1:4024 > "$out/server.log" 2>&1 &
server_pid=$!
for _ in $(seq 1 60); do
  curl -s -o /dev/null -X POST "http://127.0.0.1:$API_PORT/v1/token" 2>/dev/null && break
  kill -0 "$server_pid" 2>/dev/null || { cat "$out/server.log"; exit 1; }
  sleep 1
done

cat > "$props" <<EOF
mornawire.addr=127.0.0.1:$WIRE_PORT
mornawire.url=http://127.0.0.1:$API_PORT
mornawire.user=operator
mornawire.password=$(cat "$pw")
mornawire.schema=${SCHEMA:-20}
mornawire.spill_schema=8
recordcount=$RECORDS
writeallfields=true
readallfields=true
EOF

run() { # phase workload threads ops log
  echo "$(date +%T) $1 $2 ($3 threads, $4 operations)..."
  "$YCSB" "$1" mornawire -P "$here/workloads/workload$2" -P "$props" -p operationcount="$4" -p threadcount="$3" \
    > "$5" 2>&1 || { sed -i /mornawire.password/d "$5"; tail -20 "$5"; exit 1; }
  sed -i /mornawire.password/d "$5"   # go-ycsb echoes every property
  ! grep -q 'Got signal' "$5" || { echo "$1 $2 was interrupted"; exit 1; }
}
run load a "$LOAD_THREADS" "$RECORDS" "$out/load.log"
for w in $WORKLOADS; do run run "$w" "$THREADS" "$OPS" "$out/$w-t$THREADS.log"; done

python3 "$here/summarize.py" "$out"
echo "results in $out  (server data in $DATA_DIR; delete it when done)"
