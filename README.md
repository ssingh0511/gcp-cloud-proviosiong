# GCP Cloud Provisioning Platform

A self service, guardrail enforced platform for provisioning isolated GCP
projects on demand, modelled on how universities provision sandbox
environments for students, courses, and departments. Built with Terraform,
Python Cloud Functions, Docker, and Kubernetes.

## Why this project

This was built to demonstrate the skill set required for cloud provisioning
and platform coordination roles: creating large and complex cloud
environments, developing guardrail systems on GCP, and automating
provisioning workflows with Python and Cloud Functions.

## Architecture

```
Org / Folder
  seed project        (bootstrap: state bucket, org level provisioning SA)
  folders
    students
    courses
    shared
  provisioned projects (created dynamically by Terraform)
    student-001-sandbox
    course-cs101-env
    ...
```

Request flow:

1. A stakeholder submits a provisioning request (project name, type, budget)
   to an HTTP Cloud Function.
2. The function validates the request against naming rules and a self
   service budget cap, then queues it in Cloud Storage and publishes a
   Pub/Sub message.
3. A Cloud Build pipeline picks up the request, runs `terraform plan` and
   `terraform apply` against the project factory module.
4. The new project is created with scoped IAM service accounts, Org Policy
   guardrails, a private VPC, and a GKE cluster, ready for workloads.
5. Application containers are built with Docker, pushed to a shared
   Artifact Registry, and deployed to GKE using Workload Identity, so no
   service account key files are ever downloaded.

Ongoing compliance:

6. A Cloud Run Job runs on a daily Cloud Scheduler trigger, scans every
   project under the parent folder for drift from the required guardrails,
   and writes a JSON report to Cloud Storage.

## Design decision: Cloud Function vs Cloud Run Job

Two different compute shapes are used deliberately, not interchangeably:

- **Provisioning requests** (`cloud-functions/provision-project/`) are a
  genuine request/response pattern, a stakeholder submits a request and
  gets a response back, so this stays a Cloud Function.
- **The guardrail scan** (`cloud-run-jobs/guardrail-scan/`) starts, works
  through every project, writes a report, and exits. It doesn't respond to
  anything, so it runs as a Cloud Run Job instead, invoked directly by
  Cloud Scheduler calling the Cloud Run Admin API's run method. Pub/Sub is
  intentionally not used here: a Job has no event listener and is only
  ever started by an explicit API call, so routing a scheduled trigger
  through Pub/Sub would only add a translation hop with no benefit.
  Building this one from a hand written Dockerfile (rather than letting
  Cloud Functions build it via Buildpacks) also keeps the Docker story in
  this project genuine rather than abstracted away.

## Repository layout

```
terraform/
  modules/
    project-factory/    creates a single project, enables APIs, sets a budget
    iam/                 scoped service accounts, Workload Identity binding
    guardrails/           Org Policy constraints applied to every project
    network/              private VPC, subnet, restrictive firewall rules
    gke/                   private regional GKE cluster
    artifact-registry/     shared Docker repository
    guardrail-scan-job/    Cloud Run Job + Cloud Scheduler for the compliance scan
  environments/
    seed/                bootstrap project: state bucket, org level SA, scan job
    dev/                  provisions projects for a map of units
    prod/
cloud-functions/
  provision-project/     Python Cloud Function handling provisioning requests
cloud-run-jobs/
  guardrail-scan/         run to completion compliance scan, own Dockerfile
docker/
  sample-app/            demo workload used to prove the platform end to end
k8s/                      Deployment, Service, HPA, Workload Identity binding
cloudbuild.yaml           CI/CD pipeline: terraform apply, docker build, deploy
```

## Guardrails enforced on every provisioned project

- No external IPs on Compute Engine instances
- Resource creation restricted to approved regions
- Uniform bucket level access required on all Cloud Storage buckets
- Service account key creation disabled (Workload Identity only)
- Mandatory budget alert at 50%, 80%, and 100% of the monthly cap
- Self service requests capped at a maximum monthly budget, larger
  requests require manual approval

## Running it

```bash
# Bootstrap (one time, manual project creation first)
cd terraform/environments/seed
terraform init && terraform apply

# Provision units
cd ../dev
cp units.auto.tfvars.example units.auto.tfvars   # fill in real values
terraform init && terraform plan && terraform apply

# Deploy the sample workload
docker build -t sample-app docker/sample-app
kubectl apply -f k8s/
```

## Testing

- The Cloud Function's validation logic is covered by unit tests in
  `cloud-functions/provision-project/test_main.py`.
- The guardrail scan's label check logic is covered by unit tests in
  `cloud-run-jobs/guardrail-scan/test_main.py`.

Both run with `pytest`.

## Notes

This is a portfolio project built to demonstrate the architecture and code
patterns involved in GCP project provisioning at scale. Some values
(project IDs, folder IDs, billing account) are placeholders and need to be
replaced with real values before applying against a live GCP organisation.
