#!/usr/bin/env bash
# Fail if anything that must not leave the company is in the kit: user home
# paths, credentials, private keys, cloud keys, Terraform state, engine
# source. Runs over tracked and untracked files except .git and bin/.
# Usage: scripts/scan-secrets.sh
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
status=0
report() { echo "FAIL: $1"; status=1; }

# Text patterns. Variable references like $password are allowed; literals are not.
patterns=(
  '/home/[a-z][a-z0-9_]*_[a-z]+_com/'        # cloud login home dirs
  '[A-Za-z]:[\\/]Users[\\/]'                   # Windows user paths
  '/c/Users/'
  'password *= *[^$ ]'                          # literal password assignment
  'mornawire\.password=[^$]'
  'BEGIN (RSA |EC |OPENSSH |)PRIVATE KEY'
  'AKIA[0-9A-Z]{16}'
  'AIza[0-9A-Za-z_-]{35}'
  '"private_key":'
  'ya29\.[0-9A-Za-z_-]+'
)
for p in "${patterns[@]}"; do
  hits=$(grep -rIEn --exclude-dir=.git --exclude-dir=bin --exclude=scan-secrets.sh "$p" . || true)
  [ -z "$hits" ] || report "pattern '$p':"$'\n'"$hits"
done

# Files that must not exist.
while IFS= read -r f; do
  report "forbidden file $f"
done < <(find . -path ./.git -prune -o \( -name '*.tfstate' -o -name '*.tfstate.*' -o -name '*.tfplan' -o -name 'terraform.tfvars' -o -name '*.pem' -o -name '*.key' -o -name '*.p12' \) -print)
[ -d infra/gcp/single-node/.terraform ] && report "infra/gcp/single-node/.terraform present"

# Engine source must not be here.
rs=$(find . -path ./.git -prune -o -name '*.rs' -print)
[ -z "$rs" ] || report "Rust source in kit:"$'\n'"$rs"
for d in crates src docs experiments; do [ -e "$d" ] && report "engine folder $d present"; done

# Binaries in bin/ and drivers/ must be stripped and listed in SHA256SUMS.
while IFS= read -r f; do
  grep -q ELF < <(head -c 4 "$f") || { report "$f is not a Linux ELF binary"; continue; }
  if command -v file >/dev/null && grep -q 'not stripped' < <(file -b "$f"); then report "$f is not stripped"; fi
  listed=${f#bin/}; [ "$f" = "$listed" ] && listed="../$f"
  grep -q " $listed\$" bin/SHA256SUMS 2>/dev/null || report "$f not listed in bin/SHA256SUMS"
done < <(find bin drivers -type f ! -name '*.md' ! -name 'SHA256SUMS*' ! -name 'release.pub' 2>/dev/null)

[ $status -eq 0 ] && echo "scan clean"
exit $status
