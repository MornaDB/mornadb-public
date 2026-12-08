# Drivers

Client binaries a validator needs to drive MornaDB from outside the server
process. Stripped release builds, listed in `../bin/SHA256SUMS`.

| File | What it is | Used by |
| --- | --- | --- |
| `go-ycsb` | pingcap/go-ycsb (Apache-2.0) with the MornaDB wire-protocol binding, TLS build, Linux x86-64 | `../benchmarks/ycsb/run-local.sh`, `run-gcp.sh` |

The MornaDB binding source is not public; the rest of go-ycsb is the
upstream project. The binding speaks MornaDB's native wire protocol over
TLS. Properties it reads:

| Property | Meaning |
| --- | --- |
| `mornawire.addr` | host:port of the wire listener |
| `mornawire.url` | https URL of the admin API (token, schema creation) |
| `mornawire.ca` | PEM of the server's CA (TLS) |
| `mornawire.user`, `mornawire.password` | database account; pass via a `-P` properties file, never on the command line |
| `mornawire.schema` | table schema id for this run (fresh per run) |
| `mornawire.spill_schema` | schema id for the spill table |

Standard SQL drivers (Flight SQL, JDBC) are not required for the published
benchmarks and are not included yet.
