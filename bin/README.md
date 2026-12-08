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

## Versions

Each public release has a folder, `bin/<version>/`, with its `SHA256SUMS` and a
README: where to download the binary, its checksum, target and licence. The
binaries themselves are assets of this repository's
[releases](https://github.com/MornaDB/mornadb-public/releases), since GitHub does
not accept files over 100 MB. The files directly in `bin/` describe the
current release, the one [`../VERSION`](../VERSION) names.

| Version | Date | Target | Folder |
| --- | --- | --- | --- |
| 0.1.0 | 2026-12-08 | Linux x86-64 (x86-64-v3) | [`0.1.0/`](0.1.0/) |

## SHA256SUMS format

```
# release: <tag>   engine-commit: <40-hex>   built: <YYYY-MM-DD>   expires: <YYYY-MM-DD>
<sha256>  morna-db
<sha256>  morna-clickbench
<sha256>  ../drivers/go-ycsb
```

## Size note

`morna-db` 0.1.0 is 208 MB. GitHub rejects files over 100 MB, and Git LFS
downloads count against a bandwidth quota, so release binaries are not
committed: they are assets of the release named in their version folder.
`bin/morna-db` and `bin/morna-clickbench` are ignored by git for that reason.

## For the release engineer

Build on the release runner, never on a developer machine, then:

```bash
scripts/make-manifest.sh <tag> <engine commit> <expiry> <morna-db> <morna-clickbench> <go-ycsb>
cosign sign-blob --key release.key --output-signature bin/SHA256SUMS.sig bin/SHA256SUMS
```
