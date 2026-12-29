/**
 * Dev Environment
 *
 * Provisions one GCP project per entry in var.units (a student, course, or
 * department), each with its own IAM service accounts, guardrails, network,
 * and GKE cluster. New units are onboarded by adding an entry to units.tfvars
 * rather than writing new Terraform.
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
    prefix = "dev"
  }
}

provider "google" {
  region = var.region
}

module "project" {
  source = "../../modules/project-factory"

  for_each = var.units

  project_id            = each.value.project_id
  project_display_name  = each.value.display_name
  folder_id             = each.value.folder_id
  billing_account_id    = var.billing_account_id
  owner                 = each.key
  environment           = "sandbox"
  monthly_budget_amount = each.value.monthly_budget_amount
}

module "guardrails" {
  source = "../../modules/guardrails"

  for_each = var.units

  project_id = module.project[each.key].project_id
}

module "iam" {
  source = "../../modules/iam"

  for_each = var.units

  project_id = module.project[each.key].project_id
}

module "network" {
  source = "../../modules/network"

  for_each = var.units

  project_id  = module.project[each.key].project_id
  name_prefix = each.key
  region      = var.region
}

module "gke" {
  source = "../../modules/gke"

  for_each = var.units

  project_id                  = module.project[each.key].project_id
  name_prefix                 = each.key
  region                       = var.region
  network_self_link           = module.network[each.key].network_self_link
  subnet_self_link            = module.network[each.key].subnet_self_link
  pods_range_name              = module.network[each.key].pods_range_name
  services_range_name          = module.network[each.key].services_range_name
  node_service_account_email  = module.iam[each.key].gke_node_sa_email
}
