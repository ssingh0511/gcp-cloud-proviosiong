variable "project_id" {
  description = "Globally unique GCP project ID, e.g. student-001-sandbox"
  type        = string
}

variable "project_display_name" {
  description = "Human readable project name"
  type        = string
}

variable "folder_id" {
  description = "Parent folder ID this project is created under (e.g. students, courses)"
  type        = string
}

variable "billing_account_id" {
  description = "Billing account ID to link the project to"
  type        = string
}

variable "owner" {
  description = "Label value identifying who the project belongs to, e.g. a student or course code"
  type        = string
}

variable "environment" {
  description = "Environment label, e.g. sandbox, dev, prod"
  type        = string
  default     = "sandbox"
}

variable "extra_labels" {
  description = "Additional labels to apply to the project"
  type        = map(string)
  default     = {}
}

variable "enabled_apis" {
  description = "List of GCP APIs to enable on this project"
  type        = list(string)
  default = [
    "compute.googleapis.com",
    "container.googleapis.com",
    "iam.googleapis.com",
    "artifactregistry.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "cloudfunctions.googleapis.com",
    "cloudbuild.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
  ]
}

variable "monthly_budget_amount" {
  description = "Monthly spend cap for the project. Null skips budget creation."
  type        = number
  default     = null
}

variable "budget_currency" {
  description = "Currency code for the budget amount"
  type        = string
  default     = "AUD"
}
