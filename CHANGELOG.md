# Changelog

Public MornaDB binaries published for this benchmark kit, newest first.
`.github/workflows/release.yml` adds an entry for each release; the binary
licence is in [`LICENSE-BINARY.md`](LICENSE-BINARY.md).

<!-- new releases are added below this line -->

## 0.1.0 (2026-12-08)

- Binary: `morna-db`, prints `morna-db 0.1.0`.
- Target: Linux x86-64, x86-64-v3 (needs AVX2). Stripped release build with
  the PostgreSQL wire protocol and Arrow Flight SQL. Installed single-node
  with `--standalone`; no neural code.
- Download: https://github.com/MornaDB/mornadb-public/releases/download/v0.1.0/morna-db
  (also at https://github.com/MornaDB/ClickBench/releases/download/mornadb-0.1.0/morna-db,
  which the ClickBench entry's `install` downloads). Notes: [`bin/0.1.0/`](bin/0.1.0/).
- SHA-256: `6ac82746608f0adbb28ef90f686fe814ef75bd1817bc5f757dd1d8d3a6b933ca`
- Used for the ClickBench results dated 2026-12-08 (c6a.4xlarge).
