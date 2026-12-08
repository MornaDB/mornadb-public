# Validation gate

Nothing in this kit, and no binary, is shared outside the company until every
box below is ticked. The engine repository stays private at every stage.

## A. Protect the source and the binaries

- [ ] Engine repository visibility is PRIVATE (checked 7 Nov 2026: private).
- [ ] `crates/neural` and `crates/perception` are not in any distributed
      binary. Release job builds with `--features flight-sql` only and fails
      if `morna-neural` appears in `cargo tree`.
- [ ] Release binaries are stripped (`strip --strip-all`), built with
      `--locked`, without the `profile` feature.
- [ ] `bin/SHA256SUMS` committed with the engine commit hash; `SHA256SUMS.sig`
      signed with the release key (cosign or GPG). Public key published in
      `bin/README.md`.
- [ ] Binaries committed to this private repo (Git LFS above 50 MB) and shared
      only through it, or a bucket we control, with the signature alongside.
- [ ] `LICENSE.md` reviewed by counsel: run and publish results
      allowed; reverse engineering, redistribution and derived works forbidden.
- [ ] Counsel confirms publishing group-by and tile-path timings does not
      disclose pending claims ahead of filing.

## B. Keep private material out of the kit

- [ ] `scripts/scan-secrets.sh` passes (no user paths, keys, passwords,
      private hostnames, Terraform state).
- [ ] No engine source, `docs/`, `experiments/`, `notes.md` or
      `preferences.md` content in the kit.
- [ ] Every result log has password properties stripped.
- [ ] Terraform state, tfvars and `.terraform/` are absent (gitignored and
      checked with `git ls-files`).

## C. Completeness of the kit

- [ ] `DATASETS.md` checksums generated from the actual files used
      (`benchmarks/clickbench/expected/hits.sha256`).
- [ ] `benchmarks/clickbench/expected/answers.sha256` regenerated from a release binary.
- [ ] `METHODOLOGY.md` section 6 open items either done or stated as not done
      in the public release notes.
- [ ] Each result folder has `machine.txt`, raw logs and a README whose
      numbers the summariser reproduces exactly.

## D. Clean-room end-to-end validation (the gate)

Run by someone other than the author, or by a fresh agent session, with:
a new VM, this kit, the signed binaries and the public dataset only. No
access to the private repository, no help from the author beyond the kit.

- [ ] `scripts/verify-binaries.sh` passes on the downloaded binaries.
- [ ] ClickBench 100M: load row count 99,997,497; 43 queries, 0 errors;
      all answer digests PASS; hot total within 10% of the published run on
      the same machine shape.
- [ ] The validator wrote down each step that needed information not in the
      kit. Each such step is a defect; fix the kit and rerun.
- [ ] The validator's result folder is committed under `results/` with
      `validator: <name>` in its README.

## E. Release

- [ ] Tag the kit (`kit-YYYY-MM-DD`) and the engine commit it validates.
- [ ] Disclosure model decided: named validators under NDA first, public
      after their reports are in.
- [ ] Public release notes list what was measured, what was not, and the
      caveats in `METHODOLOGY.md` sections 2, 3 and 4 verbatim.
