# Binaries

Stripped release builds, no debug information, no symbols, built with
`cargo build --release --locked --features flight-sql` from one tagged
commit of the private engine repository. The protected `neural` feature is
not compiled in. `../scripts/make-manifest.sh` refuses a binary that is not
stripped or that contains the protected crate.

| File | What it is | Target |
| --- | --- | --- |
| `morna-db` | server | Linux x86-64 |
| `morna-clickbench` | embedded ClickBench harness | Linux x86-64 |
| `SHA256SUMS` | digests plus release tag, engine commit, build and expiry dates | |
| `SHA256SUMS.sig` | detached signature over `SHA256SUMS` | |
| `release.pub` | the public key the signature verifies against | |

Client-side binaries live in `../drivers/` and are listed in the same
`SHA256SUMS`.

Verify before running anything:

```bash
../scripts/verify-binaries.sh
```

## SHA256SUMS format

```
# release: <tag>   engine-commit: <40-hex>   built: <YYYY-MM-DD>   expires: <YYYY-MM-DD>
<sha256>  morna-db
<sha256>  morna-clickbench
<sha256>  ../drivers/go-ycsb
```

## Size note

`morna-db` and `morna-clickbench` are expected to be tens of megabytes each.
GitHub rejects files over 100 MB and warns over 50 MB; if a build crosses
50 MB, track it with Git LFS (`git lfs track "bin/*" "drivers/*"`) before
committing.

## For the release engineer

Build on the release runner, never on a developer machine, then:

```bash
scripts/make-manifest.sh <tag> <engine commit> <expiry> <morna-db> <morna-clickbench> <go-ycsb>
cosign sign-blob --key release.key --output-signature bin/SHA256SUMS.sig bin/SHA256SUMS
```
