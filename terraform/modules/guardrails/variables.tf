variable "project_id" {
  description = "GCP project ID to apply guardrail policies to"
  type        = string
}

variable "allowed_domains" {
  description = "Domains (as Cloud Identity/Workspace customer IDs) permitted to hold IAM roles on this project"
  type        = list(string)
  default     = []
}

variable "allowed_regions" {
  description = "Regions/multi-regions resources are allowed to be created in"
  type        = list(string)
  default     = ["australia-southeast1", "australia-southeast2", "asia-southeast1"]
}
