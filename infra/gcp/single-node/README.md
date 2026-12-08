# Single node on GCP (phase A)

One MornaDB VM and one load-generator VM in the same zone, for benchmarks:
disk latency, YCSB a/b/c at 1M and 10M, ClickBench 100M, restart and reboot
under load, backup and restore. Not production.

Creates: a private VPC and subnet, one service account per VM (no project
roles), an IAP SSH rule, a client-to-database rule on `database_ports`, the
data disk (`data_disk_type`, formatted and mounted at `/mnt/disks/mornadb`
by `bootstrap.sh`), the database VM (ARM64 image for `c4a-`/`t2a-`
machines, x86-64 otherwise), the client VM (x86-64, `client_machine_type`,
null for none) and, with `billing_account`, a budget alert at 50% and 90%
of `budget_usd` for resources labelled with this run.

## Check locally (no cloud access)

```sh
terraform init -backend=false
terraform fmt -check -recursive
terraform validate
terraform test
python -m unittest test_deploy
```

## Apply

```sh
cp terraform.tfvars.example terraform.tfvars   # decisions 1-4 and 6
terraform init
terraform plan -out=create.tfplan
terraform show create.tfplan
terraform apply create.tfplan
```

Then install a verified package (see [../package](../package/README.md)):

```sh
python deploy.py --archive PACKAGE.tar.gz --sha256 APPROVED_SHA256 --check-only
python deploy.py --archive PACKAGE.tar.gz --sha256 APPROVED_SHA256
terraform output -raw ssh_database
terraform output -raw ssh_client
```

## Tear down

Save results first: the destroy deletes both VMs and the data disk.

```sh
terraform plan -destroy -out=cleanup.tfplan
terraform show cleanup.tfplan
terraform apply cleanup.tfplan
terraform state list        # must be empty
```

## Open before the first apply

- Decided 3 Nov 2026: x86-64 `c4-highcpu-16`, served on the VM's internal
  IP with TLS from a per-run CA (`deploy.py` passes `--listen` and copies
  the CA to the client VM; firewall opens 8744 and 8746 to the client VM
  only). go-ycsb's MornaWire binding takes `mornawire.ca`.
- The ARM64 cross-build writes `target/gcp-arm64-build` on the host; move it to
  the shared Docker target volume (disk rule).
- Rebuild the package from the current head (the format bump, 2 Nov).
- go-ycsb reaches the client VM by `gcloud compute scp` over IAP (no NAT).
