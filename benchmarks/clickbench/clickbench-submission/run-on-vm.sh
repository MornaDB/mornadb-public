#!/bin/bash
# Run the ClickBench entry on a VM you launched yourself, prepared and driven
# exactly as ClickBench's own automation (run-benchmark.sh + cloud-init.sh.in
# at ClickBench e5d866df) prepares and drives it:
#   - stop ext4's background inode zeroing (remount noinit_itable), as they do,
#     so the first cold reads are not sharing the gp2 volume with it
#   - a 16 GB swapfile (their OOM headroom for loads) and earlyoom
#   - wget curl git jq installed
#   - clone ClickBench, place mornadb/ beside the other systems so ../lib
#     resolves, print the same header lines, run benchmark.sh under the same
#     10 h timeout, print disk usage before and after, the instance type and
#     the total time
# Then convert the log to the results JSON and validate it with their script.
# The only differences from cloud-init: this runs as ubuntu with sudo, the
# log is not posted to play.clickhouse.com, and the machine is not shut down.
#
# Reference machine: AWS c6a.4xlarge, Ubuntu 24.04, 500 GB gp2 root, nothing
# else attached. Copy this repository's benchmarks/clickbench/
# clickbench-submission/ (and, for a pre-release binary, the binary) to the
# VM, then:
#   MACHINE=c6a.4xlarge MORNA_CLICKBENCH_URL=file:///home/ubuntu/morna-clickbench \
#   MORNA_CLICKBENCH_SHA256=<digest> bash run-on-vm.sh 2>&1 | tee ~/run.log
set -euo pipefail
MACHINE=${MACHINE:-c6a.4xlarge}
TIMEOUT=${TIMEOUT:-36000}
here=$(cd "$(dirname "$0")" && pwd)
work=${WORK:-$HOME/clickbench-run}
export HOME="${HOME:-/home/ubuntu}"
export DEBIAN_FRONTEND=noninteractive

# Machine preparation, as cloud-init.sh.in does it.
sudo mount -o remount,noinit_itable / || echo "remount noinit_itable: not applicable on this filesystem"
if [ ! -f /swapfile ]; then
  sudo fallocate -l 16G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile >/dev/null && sudo swapon /swapfile
fi
sudo apt-get update -y >/dev/null
sudo apt-get install -y wget curl git jq earlyoom >/dev/null
sudo systemctl enable --now earlyoom >/dev/null 2>&1 || true

mkdir -p "$work" && cd "$work"
[ -d ClickBench ] || git clone --depth 1 https://github.com/ClickHouse/ClickBench
echo "ClickBench at $(git -C ClickBench rev-parse --short HEAD)"
rm -rf ClickBench/mornadb && cp -R "$here/mornadb" ClickBench/mornadb
chmod +x ClickBench/mornadb/{benchmark.sh,install,start,stop,check,load,query,data-size,make-json.sh}
cd ClickBench/mornadb
rm -f log

# The same header lines their log carries.
echo -n 'System name: ' | tee -a log; jq -r '.system' template.json | tee -a log
echo -n 'Proprietary: ' | tee -a log; jq -r '.proprietary' template.json | tee -a log
echo -n 'Tuned: ' | tee -a log; jq -r '.tuned' template.json | tee -a log
echo -n 'Tags: ' | tee -a log; jq -c -r '.tags' template.json | tee -a log
echo 'ClickBench PR: ' | tee -a log
echo -n 'Disk usage before: ' | tee -a log; df -B1 / | tail -n1 | awk '{ print $3 }' | tee -a log
{ echo "machine: $MACHINE"; lscpu | grep -E '^(Model name|CPU\(s\)|Thread|Core)'; free -g | head -2; df -h / | tail -1; uname -r; } | tee machine.txt

SECONDS=0
timeout "$TIMEOUT" ./benchmark.sh 2>&1 | tee -a log

echo -n 'Disk usage after: ' | tee -a log; df -B1 / | tail -n1 | awk '{ print $3 }' | tee -a log
echo 'System: mornadb' | tee -a log
echo -n 'Machine: ' | tee -a log
token=$(curl -sS -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600" 2>/dev/null || true)
curl -sS -H "X-aws-ec2-metadata-token: $token" 'http://169.254.169.254/latest/meta-data/instance-type' 2>/dev/null | tee -a log || echo "$MACHINE" | tee -a log
echo | tee -a log
echo "Total time: $SECONDS" | tee -a log

cp log log.txt
./make-json.sh "$MACHINE" log.txt
cd .. && (python3 validate-results.py 2>&1 | grep -i mornadb || echo "validate-results.py: no complaints about mornadb") | tee mornadb/validate.txt
echo "results: $(ls "$work"/ClickBench/mornadb/results/*/*.json), log: $work/ClickBench/mornadb/log.txt"
echo "copy back (one file at a time; scp does not expand braces remotely): for f in log.txt load.log machine.txt result.csv validate.txt; do scp ubuntu@VM:$work/ClickBench/mornadb/\$f .; done; scp -r ubuntu@VM:$work/ClickBench/mornadb/results ."
