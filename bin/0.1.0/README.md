# morna-db 0.1.0

Released 8 December 2026. The server binary behind the
[ClickBench results of that day](../../benchmarks/clickbench/results/2026-12-08-aws-c6a.4xlarge-server/)
(AWS c6a.4xlarge, run by ClickBench's own driver).

| | |
| --- | --- |
| Download | [`morna-db`](https://github.com/MornaDB/mornadb-public/releases/download/v0.1.0/morna-db) (208 MB), from the [v0.1.0 release](https://github.com/MornaDB/mornadb-public/releases/tag/v0.1.0) |
| SHA-256 | `6ac82746608f0adbb28ef90f686fe814ef75bd1817bc5f757dd1d8d3a6b933ca` ([`SHA256SUMS`](SHA256SUMS)) |
| `morna-db --version` | `morna-db 0.1.0` |
| Target | Linux x86-64, x86-64-v3 (needs AVX2) |
| Build | Stripped release build with the PostgreSQL wire protocol and Arrow Flight SQL |
| Licence | [`LICENSE-BINARY.md`](../../LICENSE-BINARY.md) |

The binary is a release asset, not a file in this folder: GitHub does not
accept files over 100 MB in a repository. This folder keeps its checksum and
notes. The same file is also published at
<https://github.com/MornaDB/ClickBench/releases/download/mornadb-0.1.0/morna-db>,
which the ClickBench entry's `install` script downloads.

## Download and verify

From the root of this repository:

```bash
curl -fsSL -o bin/0.1.0/morna-db https://github.com/MornaDB/mornadb-public/releases/download/v0.1.0/morna-db
scripts/verify-binaries.sh bin/0.1.0
bin/0.1.0/morna-db --version
```

To reproduce the published numbers with this binary, see
[Running the ClickBench entry](../../DEVELOPING.md#running-the-clickbench-entry).
