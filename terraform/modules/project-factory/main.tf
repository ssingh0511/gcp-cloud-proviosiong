/**
 * Project Factory Module
 *
 * Creates a single, isolated GCP project under a parent folder, enables the
 * required APIs, links billing, and attaches a budget alert. This module is
 * called once per "unit" (student, course, department, environment) to
 * replicate a university style project provisioning workflow.
 */

resource "google_project" "this" {
  name            = var.project_display_name
  project_id      = var.project_id
  folder_id       = var.folder_id
  billing_account = var.billing_account_id

  labels = merge(
    {
      owner       = var.owner
      environment = var.environment
      managed_by  = "terraform"
    },
    var.extra_labels
  )
}

resource "google_project_service" "apis" {
  for_each = toset(var.enabled_apis)

  project                    = google_project.this.project_id
  service                    = each.value
  disable_dependent_services = true
  disable_on_destroy         = false
}

resource "google_billing_budget" "this" {
  count = var.monthly_budget_amount != null ? 1 : 0

  billing_account = var.billing_account_id
  display_name    = "${var.project_id}-monthly-budget"

  budget_filter {
    projects = ["projects/${google_project.this.number}"]
  }

  amount {
    specified_amount {
      currency_code = var.budget_currency
      units         = tostring(var.monthly_budget_amount)
    }
  }

  threshold_rules {
    threshold_percent = 0.5
  }
  threshold_rules {
    threshold_percent = 0.8
  }
  threshold_rules {
    threshold_percent = 1.0
  }
}
