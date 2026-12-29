/**
 * IAM Module
 *
 * Creates dedicated, narrowly scoped service accounts for a project rather
 * than relying on default or broadly privileged accounts. Each service
 * account is bound only to the roles it needs.
 */

resource "google_service_account" "gke_node_sa" {
  project      = var.project_id
  account_id   = "gke-node-sa"
  display_name = "GKE Node Service Account"
  description  = "Minimal permissions SA attached to GKE node pools"
}

resource "google_project_iam_member" "gke_node_roles" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/monitoring.viewer",
    "roles/artifactregistry.reader",
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.gke_node_sa.email}"
}

resource "google_service_account" "app_sa" {
  project      = var.project_id
  account_id   = "app-workload-sa"
  display_name = "Application Workload Service Account"
  description  = "Used by workloads via Workload Identity, scoped per application need"
}

resource "google_project_iam_member" "app_sa_roles" {
  for_each = toset(var.app_sa_roles)

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.app_sa.email}"
}

# Workload Identity binding: allows the Kubernetes service account to
# impersonate the GCP service account, removing the need for downloaded keys.
resource "google_service_account_iam_member" "workload_identity_binding" {
  service_account_id = google_service_account.app_sa.name
  role                = "roles/iam.workloadIdentityUser"
  member              = "serviceAccount:${var.project_id}.svc.id.goog[${var.k8s_namespace}/${var.k8s_service_account}]"
}

resource "google_service_account" "terraform_sa" {
  count = var.create_terraform_sa ? 1 : 0

  project      = var.project_id
  account_id   = "terraform-provisioner"
  display_name = "Terraform Provisioning Service Account"
  description  = "Used by CI/CD to run terraform plan and apply against this project"
}
