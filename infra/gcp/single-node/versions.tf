terraform {
  required_version = ">= 1.7, < 2.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
  # Bill API quota (the budget API needs one) to the project, not to the
  # operator's local credentials.
  billing_project       = var.project_id
  user_project_override = true
}
