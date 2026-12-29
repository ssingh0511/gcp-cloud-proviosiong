variable "seed_project_id" {
  description = "The manually created bootstrap project ID"
  type        = string
}

variable "parent_folder_id" {
  description = "Org folder ID that Students, Courses, and Shared folders are created under"
  type        = string
}

variable "region" {
  type    = string
  default = "australia-southeast1"
}

variable "guardrail_scan_image" {
  description = "Fully qualified image reference for the guardrail scan container"
  type        = string
}
