# Contributing

Thank you for helping check MornaDB's published benchmark numbers.

## What this repository is

This repository holds the benchmark kit: the scripts that ran the published
numbers, the query text, the raw results, the drivers and the documents that
describe the method. The MornaDB engine source is private and is not here.
Changes to the engine itself cannot be proposed through this repository.

Before you start, read [`DEVELOPING.md`](DEVELOPING.md) (layout, how to run
the benchmarks and the checks), [`METHODOLOGY.md`](METHODOLOGY.md) and
[`DATASETS.md`](DATASETS.md), and agree to follow the
[code of conduct](CODE_OF_CONDUCT.md).

## Reporting a reproduction problem

If you run the kit and get a different answer, a different timing or an
error, open an issue with the **Reproduction problem** form. Include:

- the commands you ran, unchanged;
- the `SHA256SUMS` lines of the binaries you ran;
- `machine.txt` (or `lscpu`, memory, disk and kernel) for the machine;
- the dataset checksums;
- the whole output folder, or the relevant logs attached to the issue.

An answer digest that differs from `benchmarks/clickbench/expected/` is a
correctness finding and is handled before any timing question.

Questions about how a published number was produced use the **Results
question** form. A bug in a script, query file or document uses the
**Script bug** form.

Do not report security vulnerabilities in public issues. See
[`SECURITY.md`](SECURITY.md).

## Proposing a script or document fix

1. Fork the repository and create a branch from `main`.
2. Keep the change small and focused on one problem.
3. Do not edit published raw results under `benchmarks/*/results/` or the
   ClickBench `results/` JSON. A new run goes in a new folder.
4. Run the checks the CI runs, where you can (see
   [`DEVELOPING.md`](DEVELOPING.md#checks)): `shellcheck` and `bash -n` on
   changed shell scripts, `ruff check` on changed Python files, and
   `scripts/scan-secrets.sh`.
5. Sign off every commit (see below) and open a pull request. Describe the
   problem, the fix and how you tested it.

A maintainer reviews each pull request. CI must pass before it is merged.

## Signing off commits (DCO)

Every commit must carry a `Signed-off-by` line certifying the
[Developer Certificate of Origin 1.1](https://developercertificate.org/):
that you wrote the change or otherwise have the right to submit it under the
repository's licence. Add the line with `git commit -s`:

```
Signed-off-by: Your Name <your.email@example.com>
```

The name and email must match the commit author. To sign off commits you
already made on your branch, run `git rebase --signoff main` and force-push
the branch.

## Licence of contributions

Contributions to this repository are made under the Apache License 2.0
([`LICENSE`](LICENSE)). The distributed binaries are covered separately by
[`LICENSE-BINARY.md`](LICENSE-BINARY.md).
