# Phase A of docs/gcp-fleet-deployment-plan.md: one MornaDB node and one
# load-generator VM in the same zone, for benchmarks only. No public IPs; SSH
# through IAP; the client reaches the database only on the listed ports. No
# binary, password or source passes through Terraform. Everything here,
# including the data disk, is deleted by a reviewed destroy.
locals {
  arm64 = can(regex("^(c4a|t2a)-", var.machine_type))
  image = local.arm64 ? "ubuntu-os-cloud/ubuntu-2404-lts-arm64" : "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
  labels = {
    application = "mornadb"
    purpose     = "benchmark"
    run         = var.name
  }
  metadata = {
    enable-oslogin           = "TRUE"
    block-project-ssh-keys   = "TRUE"
    disable-legacy-endpoints = "TRUE"
  }
}

resource "google_project_service" "required" {
  for_each           = toset(["compute.googleapis.com", "iap.googleapis.com", "oslogin.googleapis.com", "iam.googleapis.com", "storage.googleapis.com"])
  service            = each.key
  disable_on_destroy = false
}

resource "google_compute_network" "bench" {
  name                    = var.name
  auto_create_subnetworks = false
  depends_on              = [google_project_service.required]
}

resource "google_compute_subnetwork" "bench" {
  name                     = var.name
  network                  = google_compute_network.bench.id
  region                   = var.region
  ip_cidr_range            = "10.74.0.0/24"
  private_ip_google_access = true
}

# One identity per VM, with no project roles: the firewall rules name them.
resource "google_service_account" "database" {
  account_id   = "${var.name}-db"
  display_name = "MornaDB benchmark database VM (no project roles)"
  depends_on   = [google_project_service.required]
}

resource "google_service_account" "client" {
  count        = var.client_machine_type == null ? 0 : 1
  account_id   = "${var.name}-client"
  display_name = "MornaDB benchmark client VM (no project roles)"
  depends_on   = [google_project_service.required]
}

resource "google_compute_firewall" "iap_ssh" {
  name                    = "${var.name}-iap-ssh"
  network                 = google_compute_network.bench.name
  source_ranges           = ["35.235.240.0/20"]
  target_service_accounts = concat([google_service_account.database.email], google_service_account.client[*].email)
  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

resource "google_compute_firewall" "client_to_database" {
  count                   = var.client_machine_type == null ? 0 : 1
  name                    = "${var.name}-client-db"
  network                 = google_compute_network.bench.name
  source_service_accounts = google_service_account.client[*].email
  target_service_accounts = [google_service_account.database.email]
  allow {
    protocol = "tcp"
    ports    = var.database_ports
  }
}

resource "google_compute_disk" "data" {
  name       = "${var.name}-data"
  zone       = var.zone
  type       = var.data_disk_type
  size       = var.data_disk_gb
  labels     = local.labels
  depends_on = [google_project_service.required]
}

resource "google_compute_instance" "database" {
  name                = "${var.name}-db"
  zone                = var.zone
  machine_type        = var.machine_type
  labels              = local.labels
  deletion_protection = false
  boot_disk {
    auto_delete = true
    initialize_params {
      image = local.image
      type  = var.data_disk_type == "pd-ssd" || var.data_disk_type == "pd-balanced" ? var.data_disk_type : "hyperdisk-balanced"
      size  = 30
    }
  }
  attached_disk {
    source      = google_compute_disk.data.id
    device_name = "mornadb-data"
    mode        = "READ_WRITE"
  }
  network_interface {
    subnetwork = google_compute_subnetwork.bench.id
    nic_type   = "GVNIC"
  }
  service_account {
    email  = google_service_account.database.email
    scopes = ["https://www.googleapis.com/auth/cloud-platform"]
  }
  metadata                = local.metadata
  metadata_startup_script = file("${path.module}/bootstrap.sh")
  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }
  lifecycle {
    precondition {
      condition     = startswith(var.zone, "${var.region}-")
      error_message = "The zone must belong to the region."
    }
  }
}

resource "google_compute_instance" "client" {
  count               = var.client_machine_type == null ? 0 : 1
  name                = "${var.name}-client"
  zone                = var.zone
  machine_type        = var.client_machine_type
  labels              = local.labels
  deletion_protection = false
  boot_disk {
    auto_delete = true
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      type  = "hyperdisk-balanced"
      size  = 30
    }
  }
  network_interface {
    subnetwork = google_compute_subnetwork.bench.id
    nic_type   = "GVNIC"
  }
  service_account {
    email  = google_service_account.client[0].email
    scopes = ["https://www.googleapis.com/auth/cloud-platform"]
  }
  metadata = local.metadata
  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }
}

resource "google_project_service" "budgets" {
  count              = var.billing_account == "" ? 0 : 1
  service            = "billingbudgets.googleapis.com"
  disable_on_destroy = false
}

data "google_project" "this" {
  count = var.billing_account == "" ? 0 : 1
}

resource "google_billing_budget" "run" {
  count           = var.billing_account == "" ? 0 : 1
  billing_account = var.billing_account
  display_name    = "${var.name} benchmark"
  budget_filter {
    projects = ["projects/${data.google_project.this[0].number}"]
    labels   = { run = var.name }
  }
  amount {
    specified_amount {
      currency_code = "USD"
      units         = tostring(var.budget_usd)
    }
  }
  threshold_rules {
    threshold_percent = 0.5
  }
  threshold_rules {
    threshold_percent = 0.9
  }
  depends_on = [google_project_service.budgets]
}

# The benchmark dataset (ClickBench Parquet files), uploaded once from the
# operator's computer: the VMs have no internet access, and reach the bucket
# over Private Google Access. Readable by the run's VMs only; deleted with the
# run, objects and all.
resource "google_storage_bucket" "dataset" {
  count                       = var.dataset_bucket ? 1 : 0
  name                        = "${var.project_id}-${var.name}-dataset"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = true
  labels                      = local.labels
  depends_on                  = [google_project_service.required]
}

resource "google_storage_bucket_iam_member" "dataset_reader" {
  count  = var.dataset_bucket ? 1 : 0
  bucket = google_storage_bucket.dataset[0].name
  role   = "roles/storage.objectViewer"
  member = google_service_account.database.member
}

# The client VM reads its load generator (go-ycsb) from the same bucket.
resource "google_storage_bucket_iam_member" "client_reader" {
  count  = var.dataset_bucket && var.client_machine_type != null ? 1 : 0
  bucket = google_storage_bucket.dataset[0].name
  role   = "roles/storage.objectViewer"
  member = google_service_account.client[0].member
}
