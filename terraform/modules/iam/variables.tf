variable "project_id" {
  description = "GCP project ID to create service accounts in"
  type        = string
}

variable "app_sa_roles" {
  description = "Roles granted to the application workload service account"
  type        = list(string)
  default = [
    "roles/cloudsql.client",
    "roles/storage.objectViewer",
  ]
}

variable "k8s_namespace" {
  description = "Kubernetes namespace the workload runs in, used for Workload Identity binding"
  type        = string
  default     = "default"
}

variable "k8s_service_account" {
  description = "Kubernetes service account name bound to the GCP service account"
  type        = string
  default     = "app-ksa"
}

variable "create_terraform_sa" {
  description = "Whether to create a dedicated Terraform provisioning service account for this project"
  type        = bool
  default     = false
}
