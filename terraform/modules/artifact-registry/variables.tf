variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "australia-southeast1"
}

variable "repository_id" {
  type    = string
  default = "shared-images"
}

variable "reader_service_accounts" {
  description = "Service account emails that should be able to pull images from this repository"
  type        = list(string)
  default     = []
}
