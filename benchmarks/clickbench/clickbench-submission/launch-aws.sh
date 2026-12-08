#!/bin/bash
# Launch ClickBench's reference machine, run the MornaDB entry on it with
# run-on-vm.sh, copy the results back and terminate the instance. Uses the
# AWS CLI with the caller's configured credentials; creates and leaves behind
# only a key pair and a security group named clickbench-mornadb (reused on
# later runs), both free.
#
# Mirrors run-benchmark.sh in the ClickBench repository: the newest
# "ubuntu-noble-24.04" HVM gp3 AMI from Canonical's account for the instance
# type's architecture, a 500 GB gp2 root with DeleteOnTermination, no other
# volumes. Differences: SSH is opened to this machine's IP so run-on-vm.sh
# can be driven and the results copied back, and the instance is terminated
# by this script rather than by cloud-init's shutdown.
#
#   MACHINE   instance type (default c6a.4xlarge)
#   BIN       a local morna-db binary to copy up instead of the release
#             (default: none; ./install fetches the release asset)
#   SHA256    its digest (default: read from SHA256SUMS beside BIN)
#   OUT       local folder for the results (default
#             ../results/<date>-aws-<machine> under this script's parent)
#   KEEP=1    leave the instance running afterwards
# Usage: bash launch-aws.sh
set -euo pipefail
export MSYS_NO_PATHCONV=1 AWS_PAGER=
MACHINE=${MACHINE:-c6a.4xlarge}
here=$(cd "$(dirname "$0")" && pwd)
BIN=${BIN:-}
if [ -n "$BIN" ] && [ ! -f "$BIN" ]; then echo "no binary at $BIN: set BIN to a staged build"; exit 1; fi
if [ -n "$BIN" ]; then SHA256=${SHA256:-$(awk '{print $1}' "$(dirname "$BIN")/SHA256SUMS")}; fi
OUT=${OUT:-$here/../results/$(date +%F)-aws-$MACHINE}
mkdir -p "$OUT"
name=clickbench-mornadb
keyfile=$HOME/.ssh/$name.pem
region=$(aws configure get region); region=${region:-us-east-2}
echo "account $(aws sts get-caller-identity --query Account --output text), region $region"

# vCPU quota for on-demand standard instances (L-1216C47A); a new account
# often has 5, and a 16-vCPU instance then fails with VcpuLimitExceeded.
need=$(aws ec2 describe-instance-types --instance-types "$MACHINE" --query 'InstanceTypes[0].VCpuInfo.DefaultVCpus' --output text)
quota=$(aws service-quotas get-service-quota --service-code ec2 --quota-code L-1216C47A --query 'Quota.Value' --output text 2>/dev/null || echo unknown)
echo "$MACHINE needs $need vCPUs; on-demand quota: $quota"
if [ "$quota" != unknown ] && [ "${quota%.*}" -lt "$need" ]; then
  echo "quota too low. Request an increase to 32 with:"
  echo "  aws service-quotas request-service-quota-increase --service-code ec2 --quota-code L-1216C47A --desired-value 32"
  exit 1
fi

# Key pair and security group (SSH from this machine only), created once.
if ! aws ec2 describe-key-pairs --key-names $name >/dev/null 2>&1; then
  aws ec2 create-key-pair --key-name $name --key-type ed25519 --query KeyMaterial --output text > "$keyfile"
  chmod 600 "$keyfile"
  echo "created key pair $name at $keyfile"
fi
[ -f "$keyfile" ] || { echo "key pair $name exists in AWS but $keyfile is missing; delete the key pair or restore the file"; exit 1; }
myip=$(curl -fsS https://checkip.amazonaws.com)
sg=$(aws ec2 describe-security-groups --filters Name=group-name,Values=$name --query 'SecurityGroups[0].GroupId' --output text 2>/dev/null || true)
if [ -z "$sg" ] || [ "$sg" = None ]; then
  vpc=$(aws ec2 describe-vpcs --filters Name=isDefault,Values=true --query 'Vpcs[0].VpcId' --output text)
  sg=$(aws ec2 create-security-group --group-name $name --description "ClickBench MornaDB run: SSH from the operator" --vpc-id "$vpc" --query GroupId --output text)
fi
aws ec2 authorize-security-group-ingress --group-id "$sg" --protocol tcp --port 22 --cidr "$myip/32" >/dev/null 2>&1 || true
echo "security group $sg, SSH from $myip"

# AMI and instance, as run-benchmark.sh picks them.
arch=$(aws ec2 describe-instance-types --instance-types "$MACHINE" --query 'InstanceTypes[0].ProcessorInfo.SupportedArchitectures[0]' --output text)
ami=$(aws ec2 describe-images --owners amazon --filters "Name=name,Values=ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04*" "Name=architecture,Values=$arch" "Name=state,Values=available" --query 'sort_by(Images, &CreationDate) | [-1].ImageId' --output text)
echo "AMI $ami ($arch)"
id=$(aws ec2 run-instances --image-id "$ami" --instance-type "$MACHINE" --key-name $name --security-group-ids "$sg" \
  --block-device-mappings 'DeviceName=/dev/sda1,Ebs={DeleteOnTermination=true,VolumeSize=500,VolumeType=gp2}' \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=clickbench-mornadb}]" \
  --query 'Instances[0].InstanceId' --output text)
echo "instance $id launching"
terminate() { if [ "${KEEP:-0}" != 1 ]; then echo "terminating $id"; aws ec2 terminate-instances --instance-ids "$id" >/dev/null; fi; }
trap terminate EXIT
aws ec2 wait instance-running --instance-ids "$id"
ip=$(aws ec2 describe-instances --instance-ids "$id" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
echo "public IP $ip; waiting for SSH"
ssh_() { ssh -i "$keyfile" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10 -o ServerAliveInterval=30 "ubuntu@$ip" "$@"; }
for _ in $(seq 1 60); do ssh_ true 2>/dev/null && break; sleep 10; done
ssh_ 'nproc; free -g | head -2; df -h / | tail -1; uname -m' | tee "$OUT/vm-shape.txt"

# The entry, and the pre-release binary if given.
scp -i "$keyfile" -q -r "$here" "ubuntu@$ip:~/clickbench-submission"
url=${MORNA_CLICKBENCH_URL:-}
if [ -n "$BIN" ]; then
  echo "copying $(basename "$BIN") ($(du -h "$BIN" | cut -f1))"
  scp -i "$keyfile" -q "$BIN" "ubuntu@$ip:~/morna-clickbench"
  url=file:///home/ubuntu/morna-clickbench
fi

# The run, their driver throughout; the log streams back here.
ssh_ "cd ~/clickbench-submission && MACHINE=$MACHINE MORNA_CLICKBENCH_URL=$url MORNA_CLICKBENCH_SHA256=${SHA256:-} bash run-on-vm.sh" 2>&1 | tee "$OUT/run.log" || echo "run-on-vm.sh exited non-zero; copying what exists"

# One file at a time: OpenSSH's scp speaks SFTP by default and does not
# expand braces on the remote side.
for f in log.txt load.log machine.txt result.csv validate.txt; do scp -i "$keyfile" -q "ubuntu@$ip:clickbench-run/ClickBench/mornadb/$f" "$OUT/" || echo "missing $f"; done
scp -i "$keyfile" -q -r "ubuntu@$ip:clickbench-run/ClickBench/mornadb/results" "$OUT/"
echo "results in $OUT"
ls -R "$OUT" | head -20
