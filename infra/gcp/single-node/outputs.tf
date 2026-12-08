output "deployment" {
  value = {
    project        = var.project_id
    zone           = var.zone
    database       = google_compute_instance.database.name
    database_ip    = google_compute_instance.database.network_interface[0].network_ip
    architecture   = local.arm64 ? "arm64" : "x86_64"
    data_disk      = google_compute_disk.data.name
    data_disk_type = var.data_disk_type
    mount          = "/mnt/disks/mornadb"
    client         = one(google_compute_instance.client[*].name)
    dataset        = one(google_storage_bucket.dataset[*].name)
  }
}

output "ssh_database" {
  value = "gcloud compute ssh ${google_compute_instance.database.name} --project=${var.project_id} --zone=${var.zone} --tunnel-through-iap"
}

output "ssh_client" {
  value = var.client_machine_type == null ? null : "gcloud compute ssh ${var.name}-client --project=${var.project_id} --zone=${var.zone} --tunnel-through-iap"
}
