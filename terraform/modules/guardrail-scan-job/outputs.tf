output "job_name" {
  value = google_cloud_run_v2_job.guardrail_scan.name
}

output "scan_service_account_email" {
  value = google_service_account.scan_job_sa.email
}
