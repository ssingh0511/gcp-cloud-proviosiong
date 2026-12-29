variable "billing_account_id" {
  type = string
}

variable "region" {
  type    = string
  default = "australia-southeast1"
}

variable "units" {
  description = "Map of provisioning units (students, courses, departments) to create projects for"
  type = map(object({
    project_id             = string
    display_name           = string
    folder_id              = string
    monthly_budget_amount  = number
  }))
}
