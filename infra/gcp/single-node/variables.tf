variable "project_id" {
  description = "Project the benchmark runs in (decision 1 in docs/gcp-fleet-deployment-plan.md)."
  type        = string
}

variable "region" {
  type = string
}

variable "zone" {
  description = "One zone of the region; the client VM shares it, so the network adds no cross-zone hop."
  type        = string
}

variable "name" {
  description = "Prefix of every resource name."
  type        = string
  default     = "mornadb-single"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,22}[a-z0-9]$", var.name))
    error_message = "Use a lowercase prefix of 2-24 characters."
  }
}

variable "machine_type" {
  description = "Database VM, for example c4a-standard-8 (ARM64 Axion) or c4-standard-8 (x86-64). No default: the family is decision 3."
  type        = string
}

variable "data_disk_type" {
  description = "Data disk; its write latency sets the update latency (decision 4). Must be supported by the machine family."
  type        = string
  default     = "hyperdisk-balanced"
  validation {
    condition     = contains(["hyperdisk-balanced", "hyperdisk-extreme", "pd-ssd", "pd-balanced"], var.data_disk_type)
    error_message = "Use hyperdisk-balanced, hyperdisk-extreme, pd-ssd or pd-balanced."
  }
}

variable "data_disk_gb" {
  description = "Data disk size. 10M YCSB rows and ClickBench 100M need room for the load plus compaction."
  type        = number
  default     = 200
  validation {
    condition     = var.data_disk_gb >= 10 && floor(var.data_disk_gb) == var.data_disk_gb
    error_message = "Use an integer size of at least 10 GiB."
  }
}

variable "client_machine_type" {
  description = "Load-generator VM (go-ycsb, x86-64); null for none."
  type        = string
  default     = "c4-standard-8"
}

variable "database_ports" {
  description = "Ports the client VM may reach on the database VM: the API (8744) and MornaWire (8746), both TLS, as the package installs them."
  type        = list(string)
  default     = ["8744", "8746"]
}

variable "billing_account" {
  description = "Billing account id for a budget alert; empty for none."
  type        = string
  default     = ""
}

variable "budget_usd" {
  description = "Monthly budget alert for resources labelled with this run's name (decision 6)."
  type        = number
  default     = 200
}

variable "dataset_bucket" {
  description = "Create a private bucket in the region for benchmark data the database VM reads (the VMs have no internet access)."
  type        = bool
  default     = true
}
