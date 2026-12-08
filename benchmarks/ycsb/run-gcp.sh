#!/usr/bin/env bash
# YCSB a, b, c at 1M records on the client VM against the database VM over
# TLS, with the settings of benchmarks/ycsb/linux.sh (load with 128 threads,
# each workload with 8 threads and 200,000 operations, every write durable).
# Needs deploy.py to have installed the server (--listen, TLS) and copied the
# run's CA to ~/mornadb-ca.pem here. Asks for the admin password; it is
# passed to go-ycsb in a private properties file, never on the command line.
# Usage: [SCHEMA=n] bash ycsb.sh gs://BUCKET DATABASE_IP  (SCHEMA: a fresh table id per run, default 20)
set -euo pipefail
bucket=$1
db=$2
out=$HOME/ycsb-results
mkdir -p "$out" "$HOME/ycsb"
gcloud storage cp "$bucket/tools/go-ycsb" "$HOME/ycsb/go-ycsb"
gcloud storage cp -r "$bucket/tools/workloads" "$HOME/ycsb/"
chmod +x "$HOME/ycsb/go-ycsb"
read -rsp "admin password: " password; echo
props=$(mktemp)
chmod 600 "$props"
trap 'rm -f "$props"' EXIT
cat > "$props" <<EOF
mornawire.addr=$db:8746
mornawire.url=https://$db:8744
mornawire.ca=$HOME/mornadb-ca.pem
mornawire.spill_schema=8
mornawire.schema=${SCHEMA:-20}
mornawire.user=admin
mornawire.password=$password
recordcount=1000000
writeallfields=true
readallfields=true
EOF
unset password
run() { # phase workload threads ops log
  echo "$(date +%T) $1 $2 ($3 threads, $4 operations)..."
  "$HOME/ycsb/go-ycsb" "$1" mornawire -P "$HOME/ycsb/workloads/workload$2" -P "$props" \
    -p operationcount="$4" -p threadcount="$3" > "$5" 2>&1 || { sed -i /mornawire.password/d "$5"; tail -20 "$5"; exit 1; }
  # go-ycsb prints every property, the password too.
  sed -i /mornawire.password/d "$5"
  ! grep -q 'Got signal' "$5" || { echo "$1 $2 was interrupted"; exit 1; }
}
run load a 128 1000000 "$out/load.log"
for w in a b c; do run run "$w" 8 200000 "$out/$w-t8.log"; done
for f in "$out"/load.log "$out"/*-t8.log; do
  echo "== $(basename "$f")"
  grep -E '^(READ|UPDATE|INSERT) ' "$f" | tail -2
done
