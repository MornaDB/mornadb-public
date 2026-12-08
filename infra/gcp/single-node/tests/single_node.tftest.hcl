mock_provider "google" {}

# Set here so an operator's terraform.tfvars in this folder does not change the tests.
variables {
  project_id          = "mornadb-bench"
  region              = "us-central1"
  zone                = "us-central1-a"
  name                = "mornadb-single"
  machine_type        = "c4a-standard-8"
  data_disk_type      = "hyperdisk-balanced"
  data_disk_gb        = 200
  client_machine_type = "c4-standard-8"
  billing_account     = ""
  budget_usd          = 200
  dataset_bucket      = true
}

run "private_benchmark_pair" {
  command = plan
  assert {
    condition     = length(google_compute_instance.database.network_interface[0].access_config) == 0 && length(google_compute_instance.client[0].network_interface[0].access_config) == 0
    error_message = "No VM may have a public IP."
  }
  assert {
    condition     = google_compute_firewall.iap_ssh.source_ranges == toset(["35.235.240.0/20"]) && one(google_compute_firewall.iap_ssh.allow).ports == tolist(["22"])
    error_message = "Only IAP SSH comes from outside the network."
  }
  assert {
    condition     = length(coalesce(google_compute_firewall.client_to_database[0].source_ranges, [])) == 0 && one(google_compute_firewall.client_to_database[0].allow).ports == tolist(["8744", "8746"])
    error_message = "Only the client VM reaches the database, on the database ports."
  }
  assert {
    condition     = google_compute_instance.database.metadata["enable-oslogin"] == "TRUE" && google_compute_instance.database.metadata["block-project-ssh-keys"] == "TRUE"
    error_message = "Use OS Login; do not inherit project SSH keys."
  }
  assert {
    condition     = google_compute_instance.database.boot_disk[0].initialize_params[0].image == "ubuntu-os-cloud/ubuntu-2404-lts-arm64"
    error_message = "An Axion machine boots the ARM64 image."
  }
  assert {
    condition     = google_compute_disk.data.labels["purpose"] == "benchmark" && google_compute_disk.data.labels["run"] == "mornadb-single"
    error_message = "Every billed resource carries the run label the budget filters on."
  }
  assert {
    condition     = alltrue([for api in google_project_service.required : api.disable_on_destroy == false])
    error_message = "Cleanup must not disable shared project APIs."
  }
  assert {
    condition     = google_storage_bucket.dataset[0].public_access_prevention == "enforced" && google_storage_bucket.dataset[0].uniform_bucket_level_access && google_storage_bucket.dataset[0].labels["run"] == "mornadb-single"
    error_message = "The dataset bucket is private, uniform access, and labelled with the run."
  }
  assert {
    condition     = google_storage_bucket_iam_member.dataset_reader[0].role == "roles/storage.objectViewer"
    error_message = "The database VM may only read the dataset."
  }
  assert {
    condition     = length(google_billing_budget.run) == 0
    error_message = "No budget without a billing account."
  }
}

run "x86_database_without_client" {
  command = plan
  variables {
    machine_type        = "c4-standard-8"
    client_machine_type = null
    data_disk_type      = "pd-ssd"
  }
  assert {
    condition     = google_compute_instance.database.boot_disk[0].initialize_params[0].image == "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
    error_message = "An x86 machine boots the amd64 image."
  }
  assert {
    condition     = length(google_compute_instance.client) == 0 && length(google_compute_firewall.client_to_database) == 0
    error_message = "No client means no client VM and no client rule."
  }
}

run "budget_with_billing_account" {
  command = plan
  variables {
    billing_account = "000000-000000-000000"
  }
  assert {
    condition     = length(google_billing_budget.run) == 1
    error_message = "A billing account adds the budget alert."
  }
}

run "reject_region_mismatch" {
  command = plan
  variables {
    zone = "us-east1-b"
  }
  expect_failures = [google_compute_instance.database]
}

run "reject_unknown_disk" {
  command = plan
  variables {
    data_disk_type = "local-ssd"
  }
  expect_failures = [var.data_disk_type]
}
