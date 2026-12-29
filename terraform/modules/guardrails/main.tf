/**
 * Guardrails Module
 *
 * Applies organisation policy constraints to a provisioned project so that
 * every project coming out of the factory is compliant by default, without
 * relying on the requester to configure it correctly.
 */

# Block external IPs on Compute Engine instances
resource "google_project_organization_policy" "no_external_ip" {
  project    = var.project_id
  constraint = "constraints/compute.vmExternalIpAccess"

  list_policy {
    deny {
      all = true
    }
  }
}

# Restrict which domains can be granted IAM roles (stops accidental public grants)
resource "google_project_organization_policy" "allowed_policy_domains" {
  project    = var.project_id
  constraint = "constraints/iam.allowedPolicyMemberDomains"

  list_policy {
    allow {
      values = var.allowed_domains
    }
  }
}

# Restrict resource creation to approved regions
resource "google_project_organization_policy" "allowed_regions" {
  project    = var.project_id
  constraint = "constraints/gcp.resourceLocations"

  list_policy {
    allow {
      values = var.allowed_regions
    }
  }
}

# Require Uniform Bucket Level Access on all Cloud Storage buckets
resource "google_project_organization_policy" "uniform_bucket_access" {
  project    = var.project_id
  constraint = "constraints/storage.uniformBucketLevelAccess"

  boolean_policy {
    enforced = true
  }
}

# Disable service account key creation - forces Workload Identity / short lived creds
resource "google_project_organization_policy" "disable_sa_key_creation" {
  project    = var.project_id
  constraint = "constraints/iam.disableServiceAccountKeyCreation"

  boolean_policy {
    enforced = true
  }
}
