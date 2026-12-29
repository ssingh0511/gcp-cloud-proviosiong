output "project_id" {
  value = google_project.this.project_id
}

output "project_number" {
  value = google_project.this.number
}

output "enabled_apis" {
  value = [for api in google_project_service.apis : api.service]
}
