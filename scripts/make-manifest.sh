#!/usr/bin/env bash
# Write bin/SHA256SUMS from release binaries. For the release engineer only:
# the inputs must come from the release job, never from a developer build.
# Refuses a binary that contains the protected crate name, or that still
# carries symbols. Signing is a separate step (cosign sign-blob / gpg).
# Usage: scripts/make-manifest.sh <release tag> <engine commit|-> <expires YYYY-MM-DD|-> <morna-db> [<morna-clickbench> <go-ycsb>]
#   "-" leaves the engine commit or the expiry out of the header. With only
#   <morna-db>, the manifest lists morna-db alone (the server-only release).
#   Optional header fields from the environment: ENGINE_VERSION (engine
#   release, e.g. 0.1.0), BINARY_VERSION (what `morna-db --version` prints),
#   TARGET (e.g. linux-x86_64-v3), BUILT (YYYY-MM-DD, default today).
set -euo pipefail
[ $# -eq 4 ] || [ $# -eq 6 ] || { sed -n '2,11p' "$0"; exit 1; }
tag=$1; commit=$2; expires=$3; shift 3
[ "$commit" = - ] || [[ $commit =~ ^[0-9a-f]{40}$ ]] || { echo "engine commit must be the full 40-hex hash or -"; exit 1; }
[ "$expires" = - ] || [[ $expires =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || { echo "expiry must be YYYY-MM-DD or -"; exit 1; }
bin=$(dirname "$0")/../bin
mkdir -p "$bin"
names=(morna-db morna-clickbench ../drivers/go-ycsb)
names=("${names[@]:0:$#}")
[ $# -eq 1 ] || mkdir -p "$bin/../drivers"
i=0
for src in "$@"; do
  name=${names[$i]}; i=$((i + 1))
  grep -q 'ELF' < <(head -c 4 "$src") || { echo "$src is not a Linux ELF binary"; exit 1; }
  if [ "$name" != ../drivers/go-ycsb ]; then
    # Protected encoders must never ship; a release build has no symbols.
    if grep -aq 'morna_neural\|morna-neural' "$src"; then echo "$src contains the protected neural crate; refusing"; exit 1; fi
    if command -v file >/dev/null && grep -q 'not stripped' < <(file -b "$src"); then echo "$src is not stripped; refusing"; exit 1; fi
  fi
  cp "$src" "$bin/$name"
done
{
  header="# release: $tag"
  [ -z "${ENGINE_VERSION:-}" ] || header+="   engine: $ENGINE_VERSION"
  [ "$commit" = - ] || header+="   engine-commit: $commit"
  [ -z "${BINARY_VERSION:-}" ] || header+="   morna-db --version: $BINARY_VERSION"
  [ -z "${TARGET:-}" ] || header+="   target: $TARGET"
  header+="   built: ${BUILT:-$(date +%F)}"
  [ "$expires" = - ] || header+="   expires: $expires"
  echo "$header"
  (cd "$bin" && sha256sum "${names[@]}")
} > "$bin/SHA256SUMS"
cat "$bin/SHA256SUMS"
echo "now sign: cosign sign-blob --key release.key --output-signature $bin/SHA256SUMS.sig $bin/SHA256SUMS"
