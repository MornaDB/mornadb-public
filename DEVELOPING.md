# Developing

How this repository is laid out, how to run MornaDB's ClickBench entry, how
to run the checks CI runs, and how binary releases and new results reach the
repository. For how to report problems and send changes, see
[`CONTRIBUTING.md`](CONTRIBUTING.md).

## Layout

| Path | What it holds |
| --- | --- |
| [`VERSION`](VERSION) | The current public `morna-db` release: version, what the binary prints, URL, SHA-256, target, date |
| [`bin/`](bin/) | `SHA256SUMS`, the manifest of the release binaries. The binaries themselves are downloaded, not committed |
| [`CHANGELOG.md`](CHANGELOG.md) | One entry per public binary release |
| [`benchmarks/clickbench/clickbench-submission/`](benchmarks/clickbench/clickbench-submission/) | The ClickBench entry in ClickBench's layout (`mornadb/`), and the scripts that run it on a VM (`launch-aws.sh`, `run-on-vm.sh`) |
| `benchmarks/clickbench/clickbench-submission/mornadb/results/` | Results JSON in ClickBench's format, one folder per date |
| [`benchmarks/clickbench/results/`](benchmarks/clickbench/results/) | Raw output of each published run: logs, `result.csv`, `machine.txt` |
| `benchmarks/clickbench/` (other files) | Query text for other systems, the embedded-harness runners, `score.py`, `summarize.py`, expected answer digests |
| [`benchmarks/ycsb/`](benchmarks/ycsb/) | YCSB workloads, runners and summariser |
| [`docker/`](docker/) | Run the ClickBench entry in a container |
| [`drivers/`](drivers/) | Client binaries (go-ycsb with the MornaDB binding) |
| [`infra/gcp/`](infra/gcp/) | Terraform and scripts for the GCP benchmark machines |
| [`scripts/`](scripts/) | Binary manifest and verification, release bookkeeping, secret scan, results check |
| [`.github/`](.github/) | CI workflows, issue and pull request templates |
| `REPORT.md`, `METHODOLOGY.md`, `DATASETS.md` | The published numbers, how they were produced, where the data comes from |

## Running the ClickBench entry

The entry is the folder
[`benchmarks/clickbench/clickbench-submission/mornadb`](benchmarks/clickbench/clickbench-submission/mornadb).
ClickBench's driver (`lib/benchmark-common.sh` in the ClickBench repository)
calls its scripts: `install`, `start`, `check`, `load`, `query`, `stop`,
`data-size`. `./install` downloads `morna-db` and checks its SHA-256 before
using it. Every way below runs those same scripts.

### 1. On a fresh c6a.4xlarge, as ClickBench does

This is how the published numbers were produced and the only way to get
numbers comparable with the leaderboard.

- With the AWS CLI configured, [`launch-aws.sh`](benchmarks/clickbench/clickbench-submission/launch-aws.sh)
  starts a c6a.4xlarge with Ubuntu 24.04 and a 500 GB gp2 root volume, runs
  the entry there with `run-on-vm.sh`, copies the results back and
  terminates the instance. Read the script's header before running it: it
  creates a key pair and a security group that allows SSH from your IP only.
- On a VM you started yourself (same shape), copy
  `benchmarks/clickbench/clickbench-submission/` to it and run
  `bash run-on-vm.sh 2>&1 | tee ~/run.log`. It prepares the machine as
  ClickBench's cloud-init does (swap file, earlyoom, packages), clones
  ClickBench, runs `benchmark.sh`, then `make-json.sh` and ClickBench's
  `validate-results.py`.

### 2. By hand on any Linux x86-64 machine

Needs a CPU with AVX2, about 30 GB of RAM and 30 GB of free disk for the
full dataset, `sudo` (the driver drops the page cache), and `git`, `curl`,
`wget`, `python3` and `psql` (`./install` installs `postgresql-client` with
apt if `psql` is missing).

```bash
git clone https://github.com/ClickHouse/ClickBench
cp -R benchmarks/clickbench/clickbench-submission/mornadb ClickBench/mornadb
cd ClickBench/mornadb
./benchmark.sh 2>&1 | tee log.txt
./make-json.sh "$(hostname)" log.txt
```

`results/<YYYYMMDD>/<name>.json` and `result.csv` are in the same folder.
The published run used ClickBench at commit `155be680`
(`git -C ClickBench checkout 155be680914213acc9b2d3d5f4d1998736533d22`).

### 3. In Docker

See [`docker/README.md`](docker/README.md): the same scripts and driver in
an Ubuntu 24.04 container, the binary pinned to `VERSION`, the dataset kept
in a named volume, and a 1M-row smoke test. Docker on macOS or Windows adds
virtualisation overhead, so its numbers are not comparable to the
c6a.4xlarge results.

## Checks

CI runs three workflows on every pull request and push to `main`. To run the
same checks locally:

| Workflow | Local command |
| --- | --- |
| `lint.yml`, shell | `bash -n <script>` and `shellcheck --external-sources --severity=warning <script>` (shellcheck 0.12.0) on every `*.sh` and the extensionless scripts in `clickbench-submission/mornadb/` |
| `lint.yml`, Python | `python -m py_compile <file>`, `ruff check` (ruff 0.17.6, settings in `ruff.toml`), and `python -m unittest test_deploy` in `infra/gcp/single-node` |
| `lint.yml`, Terraform | in `infra/gcp/single-node`: `terraform fmt -check -recursive`, `terraform init -backend=false`, `terraform validate` (no cloud credentials needed) |
| `secrets.yml` | `scripts/scan-secrets.sh` |
| `results.yml` | `python3 scripts/check-clickbench-results.py` |

Without the tools installed, run them in throwaway containers, for example
`docker run --rm -v "$PWD:/mnt" -w /mnt koalaman/shellcheck:v0.12.0 --severity=warning scripts/*.sh`
and `docker run --rm -v "$PWD:/repo" -w /repo rhysd/actionlint:1.7.12` for
the workflow files, then remove the images.

`scripts/verify-binaries.sh --fetch` downloads the current release binary
into `bin/` and checks it against `bin/SHA256SUMS`.

## Binary releases

The engine source is private, so binaries are built there and recorded
here. The flow:

1. **Engine repository.** A release tag starts its release workflow. It
   builds `morna-db` for Linux x86-64 (x86-64-v3) with the public features
   only (no neural code), strips it, checks it, and uploads it with a
   `morna-db.sha256` file as a release asset of this repository. Then it
   dispatches this repository's `release.yml` with the version, the URL and
   the digest.
2. **This repository,
   [`.github/workflows/release.yml`](.github/workflows/release.yml).** It
   downloads the binary, checks its SHA-256, that it is a Linux x86-64
   executable and what `morna-db --version` prints, then runs
   [`scripts/make-manifest.sh`](scripts/make-manifest.sh) (writes
   `bin/SHA256SUMS`) and [`scripts/set-release.sh`](scripts/set-release.sh)
   (updates `VERSION`, `CHANGELOG.md` and the README's "Current release"
   line), pushes the branch `release/morna-db-<version>` and opens a pull
   request. It never pushes to `main`. It also runs when a release is
   published here with `morna-db` and `morna-db.sha256` assets, and can be
   started by hand (Actions → Release binary → Run workflow) with a URL and
   a digest.
3. **Review.** A maintainer checks the pull request and merges it. From
   then on `docker/`, `scripts/verify-binaries.sh --fetch` and the README
   use the new binary.

`benchmarks/clickbench/clickbench-submission/mornadb/install` carries its
own default URL and digest, because ClickBench copies only that folder.
When a release is meant for a new ClickBench submission, update those two
lines in the same pull request.

## Adding a results round

1. Run the entry on the reference machine (way 1 above) with the binary in
   `VERSION`.
2. Add the raw output as a new folder
   `benchmarks/clickbench/results/<YYYY-MM-DD>-<cloud>-<machine>[-<note>]/`:
   `log.txt`, `result.csv`, `machine.txt`, `run.log`, `validate.txt` and
   `results/<YYYYMMDD>/<machine>.json`. Do not edit or delete earlier
   folders in the same pull request without saying why.
3. For a ClickBench submission, put the JSON in
   `benchmarks/clickbench/clickbench-submission/mornadb/results/<YYYYMMDD>/<machine>.json`.
4. Run `python3 scripts/check-clickbench-results.py` and
   `scripts/scan-secrets.sh`; check that no account IDs, IP addresses,
   instance IDs or personal paths are in the logs.
5. Update `REPORT.md` and `METHODOLOGY.md` where the numbers or the method
   changed, and open a pull request.

## Licences

- The scripts, queries, workflows and documents in this repository:
  Apache License 2.0 ([`LICENSE`](LICENSE)). The ClickBench query text and
  table definitions follow the ClickBench project's terms, and the YCSB
  workload files the YCSB licence.
- The `morna-db` binary and the other distributed binaries: proprietary,
  licensed only for benchmark validation and not for production use
  ([`LICENSE-BINARY.md`](LICENSE-BINARY.md)). The Docker image installs that
  binary, so the same terms apply to the image.
