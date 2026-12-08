# Security policy

## Reporting a vulnerability

Report security vulnerabilities privately. Do not open a public issue, pull
request or discussion for a vulnerability.

Use either channel:

- **GitHub private vulnerability reporting**: on this repository's
  **Security** tab, choose **Report a vulnerability**.
- **Email**: security@mornadb.com.

Include what you found, the affected binary or script (with its
`SHA256SUMS` line for a binary), the steps to reproduce, and the impact you
expect. We will acknowledge the report, keep you informed while we work on
it, and agree a disclosure date with you.

## Scope

- The scripts, workflows and documents in this repository.
- The binaries distributed with this repository and its releases
  (`morna-db`, `morna-clickbench`, `go-ycsb` with the MornaDB binding).

The binaries are licensed for benchmark validation only and are not
supported for production use (see [`LICENSE-BINARY.md`](LICENSE-BINARY.md)).
Reports about them are still welcome.
