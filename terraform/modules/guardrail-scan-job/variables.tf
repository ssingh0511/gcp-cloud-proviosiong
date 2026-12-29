variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "australia-southeast1"
}

variable "image" {
  description = "Fully qualified image reference for the guardrail scan container, e.g. REGION-docker.pkg.dev/PROJECT/shared-images/guardrail-scan:latest"
  type        = string
}

variable "parent_folder_id" {
  description = "Folder ID the scan job audits (Students, Courses, etc.)"
  type        = string
}

variable "report_bucket" {
  description = "Cloud Storage bucket the scan writes its JSON report to"
  type        = string
}

variable "schedule" {
  description = "Cron schedule for how often the scan runs"
  type        = string
  default     = "0 6 * * *" # daily at 6am
}
