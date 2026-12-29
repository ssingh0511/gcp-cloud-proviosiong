/**
 * Guardrail Scan Job Module
 *
 * Deploys the guardrail scan as a Cloud Run Job (a run to completion task,
 * not a request handler) and schedules it with Cloud Scheduler calling the
 * Cloud Run Admin API's run method directly.
 *
 * Pub/Sub is deliberately not used here. Pub/Sub exists to trigger things
 * that listen for events, and a Job has no event listener, it is only ever
 * started by an explicit call to the Admin API. Routing through Pub/Sub
 * would mean standing up a second function purely to translate a message
 * into that API call, an extra moving part with no benefit. Cloud
 * Scheduler can make that authenticated call itself.
 */

resource "google_service_account" "scan_job_sa" {
  project      = var.project_id
  account_id   = "guardrail-scan-sa"
  display_name = "Guardrail Scan Job Service Account"
  description  = "Runs the scan job; read only on org policies and project metadata"
}

resource "google_cloud_run_v2_job" "guardrail_scan" {
  project  = var.project_id
  name     = "guardrail-scan"
  location = var.region

  template {
    template {
      service_account = google_service_account.scan_job_sa.email
      timeout         = "3600s"
      max_retries     = 1

      containers {
        image = var.image
        env {
          name  = "PARENT_FOLDER_ID"
          value = var.parent_folder_id
        }
        env {
          name  = "REPORT_BUCKET"
          value = var.report_bucket
        }

        resources {
          limits = {
            cpu    = "1"
            memory = "512Mi"
          }
        }
      }
    }
  }
}

# Least privilege read access needed to list projects and inspect org
# policies. Scoped at the folder, not the org, wherever possible.
resource "google_folder_iam_member" "scan_sa_folder_roles" {
  for_each = toset([
    "roles/resourcemanager.folderViewer",
    "roles/orgpolicy.policyViewer",
  ])

  folder = var.parent_folder_id
  role   = each.value
  member = "serviceAccount:${google_service_account.scan_job_sa.email}"
}

resource "google_storage_bucket_iam_member" "scan_sa_report_writer" {
  bucket = var.report_bucket
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.scan_job_sa.email}"
}

# Dedicated service account for Cloud Scheduler. Its only permission is to
# invoke this specific Job's run method, nothing broader.
resource "google_service_account" "scheduler_sa" {
  project      = var.project_id
  account_id   = "guardrail-scan-scheduler"
  display_name = "Guardrail Scan Scheduler Service Account"
}

resource "google_cloud_run_v2_job_iam_member" "scheduler_can_run" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_job.guardrail_scan.name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.scheduler_sa.email}"
}

resource "google_cloud_scheduler_job" "guardrail_scan_trigger" {
  project  = var.project_id
  region   = var.region
  name     = "guardrail-scan-trigger"
  schedule = var.schedule
  time_zone = "Australia/Melbourne"

  http_target {
    uri         = "https://${var.region}-run.googleapis.com/v2/projects/${var.project_id}/locations/${var.region}/jobs/${google_cloud_run_v2_job.guardrail_scan.name}:run"
    http_method = "POST"

    oauth_token {
      service_account_email = google_service_account.scheduler_sa.email
      scope                  = "https://www.googleapis.com/auth/cloud-platform"
    }
  }
}
