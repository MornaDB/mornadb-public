#!/usr/bin/env bash
# Verify the downloaded binaries in bin/ against the committed SHA256SUMS and
# its detached signature. Refuses to pass when the manifest has expired or
# any listed file is missing. Run before every benchmark.
# With --fetch, first downloads a missing bin/morna-db from the URL in the
# top-level VERSION file (the current public release), and checks that
# VERSION and SHA256SUMS name the same digest.
# Usage: scripts/verify-binaries.sh [--fetch] [bin dir]
set -euo pipefail
fetch=0
if [ "${1:-}" = --fetch ]; then fetch=1; shift; fi
bin=${1:-$(dirname "$0")/../bin}
cd "$bin"
[ -f SHA256SUMS ] || { echo "bin/SHA256SUMS missing: no release manifest committed yet"; exit 1; }

if [ "$fetch" = 1 ]; then
  version_file=../VERSION
  [ -f "$version_file" ] || { echo "--fetch needs the VERSION file beside bin/"; exit 1; }
  # shellcheck source=../VERSION
  . "$version_file"
  listed=$(awk '$2 == "morna-db" {print $1}' SHA256SUMS)
  [ "$listed" = "$MORNA_DB_SHA256" ] || { echo "VERSION and SHA256SUMS name different morna-db digests"; exit 1; }
  if [ ! -f morna-db ]; then
    echo "downloading morna-db $MORNA_RELEASE from $MORNA_DB_URL"
    curl -fsSL --retry 3 -o morna-db.part "$MORNA_DB_URL"
    mv morna-db.part morna-db
  fi
fi

header=$(head -1 SHA256SUMS)
case "$header" in
  "# release:"*) ;;
  *) echo "SHA256SUMS has no release header"; exit 1 ;;
esac
expires=$(sed -n 's/.*expires: \([0-9-]*\).*/\1/p' <<<"$header")
if [ -n "$expires" ] && [ "$(date +%F)" \> "$expires" ]; then
  echo "manifest expired on $expires; fetch the current kit release"; exit 1
fi

if [ -f SHA256SUMS.sig ]; then
  if command -v cosign >/dev/null; then
    cosign verify-blob --signature SHA256SUMS.sig --key release.pub SHA256SUMS
  elif command -v gpg >/dev/null; then
    gpg --verify SHA256SUMS.sig SHA256SUMS
  else
    echo "neither cosign nor gpg found; cannot verify signature"; exit 1
  fi
else
  echo "WARNING: SHA256SUMS.sig missing; digests checked but origin not verified"
fi

grep -v '^#' SHA256SUMS | sha256sum -c --strict
for f in $(grep -v '^#' SHA256SUMS | awk '{print $2}'); do
  [ -f "$f" ] || { echo "$f is listed in SHA256SUMS but missing"; exit 1; }
  chmod +x "$f"
  grep -q 'ELF' < <(head -c 4 "$f") || { echo "$f is not a Linux ELF binary"; exit 1; }
done
echo "$header"
echo "binaries verified"
