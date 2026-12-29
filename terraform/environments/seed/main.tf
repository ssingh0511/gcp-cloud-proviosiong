/**
 * Seed Environment
 *
 * This is the one project created manually (outside Terraform) to bootstrap
 * everything else. It holds the Terraform state bucket and the org level
 * provisioning service account. Everything downstream (student, course, and
 * department projects) is created by Terraform running as this account.
 */

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }

  backend "gcs" {
    bucket = "SEED_PROJECT_ID-tfstate"
    prefix = "seed"
  }
}

provider "google" {
  project = var.seed_project_id
}

resource "google_service_account" "terraform_provisioner" {
  project      = var.seed_project_id
  account_id   = "terraform-provisioner"
  display_name = "Org level Terraform provisioning service account"
  description  = "Used by CI/CD to create and manage downstream GCP projects"
}

# Org/folder level roles needed to create new projects and link billing.
# Scope these to a folder rather than the whole org where possible.
resource "google_folder_iam_member" "provisioner_folder_roles" {
  for_each = toset([
    "roles/resourcemanager.folderAdmin",
    "roles/resourcemanager.projectCreator",
    "roles/billing.user",
  ])

  folder = var.parent_folder_id
  role   = each.value
  member = "serviceAccount:${google_service_account.terraform_provisioner.email}"
}

resource "google_storage_bucket" "tfstate" {
  project                     = var.seed_project_id
  name                         = "${var.seed_project_id}-tfstate"
  location                     = var.region
  uniform_bucket_level_access  = true
  force_destroy                = false

  versioning {
    enabled = true
  }
}

# Folder structure that downstream projects will be created under
resource "google_folder" "students" {
  display_name = "Students"
  parent       = "folders/${var.parent_folder_id}"
}

resource "google_folder" "courses" {
  display_name = "Courses"
  parent       = "folders/${var.parent_folder_id}"
}

resource "google_folder" "shared" {
  display_name = "Shared"
  parent       = "folders/${var.parent_folder_id}"
}

resource "google_storage_bucket" "guardrail_reports" {
  project                     = var.seed_project_id
  name                         = "${var.seed_project_id}-guardrail-reports"
  location                     = var.region
  uniform_bucket_level_access  = true
  force_destroy                = false

  lifecycle_rule {
    condition {
      age = 180
    }
    action {
      type = "Delete"
    }
  }
}

# Runs daily against every project under the parent folder and reports
# drift from the guardrails the project-factory module is supposed to have
# applied. See the module for why this is a Cloud Run Job triggered
# directly by Cloud Scheduler, rather than a Cloud Function behind Pub/Sub.
module "guardrail_scan" {
  source = "../../modules/guardrail-scan-job"

  project_id       = var.seed_project_id
  region            = var.region
  image             = var.guardrail_scan_image
  parent_folder_id = var.parent_folder_id
  report_bucket    = google_storage_bucket.guardrail_reports.name
}
