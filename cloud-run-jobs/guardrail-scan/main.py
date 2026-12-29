"""
Guardrail compliance scan.

A run to completion task, not a request handler: it starts, works through
every project under the target folders, checks each one against the
guardrails the project factory is supposed to have applied, writes a report
to Cloud Storage, and exits. There is no listener, no request/response
cycle, which is why this runs as a Cloud Run Job rather than a Cloud
Function.

Exit code is non zero when violations are found, so the scheduled execution
shows as failed in Cloud Run's own execution history without needing a
separate alerting path.
"""

import json
import os
import sys
from datetime import datetime, timezone

from google.cloud import resourcemanager_v3, storage
from google.cloud.orgpolicy_v2 import OrgPolicyClient

REQUIRED_LABELS = {"owner", "environment", "managed_by"}

REQUIRED_ENFORCED_POLICIES = {
    "constraints/compute.vmExternalIpAccess",
    "constraints/storage.uniformBucketLevelAccess",
    "constraints/iam.disableServiceAccountKeyCreation",
}

REPORT_BUCKET = os.environ.get("REPORT_BUCKET", "provisioning-guardrail-reports")
PARENT_FOLDER_ID = os.environ.get("PARENT_FOLDER_ID")


def list_projects_under_folder(folder_id: str):
    client = resourcemanager_v3.ProjectsClient()
    request = resourcemanager_v3.ListProjectsRequest(parent=f"folders/{folder_id}")
    return list(client.list_projects(request=request))


def check_labels(project) -> list:
    missing = REQUIRED_LABELS - set(project.labels.keys())
    return [f"missing required label: {label}" for label in sorted(missing)]


def check_org_policies(project_id: str) -> list:
    client = OrgPolicyClient()
    parent = f"projects/{project_id}"
    violations = []

    existing = set()
    for policy in client.list_policies(parent=parent):
        existing.add(policy.name.split("/")[-1])

    for constraint in REQUIRED_ENFORCED_POLICIES:
        if constraint not in existing:
            violations.append(f"required org policy not enforced: {constraint}")

    return violations


def scan_project(project) -> dict:
    violations = []
    violations.extend(check_labels(project))
    try:
        violations.extend(check_org_policies(project.project_id))
    except Exception as exc:  # org policy API errors shouldn't kill the whole scan
        violations.append(f"could not verify org policies: {exc}")

    return {
        "project_id": project.project_id,
        "state": project.state.name,
        "compliant": len(violations) == 0,
        "violations": violations,
    }


def write_report(report: dict) -> str:
    client = storage.Client()
    bucket = client.bucket(REPORT_BUCKET)
    filename = f"scans/{report['scanned_at']}.json"
    blob = bucket.blob(filename)
    blob.upload_from_string(json.dumps(report, indent=2), content_type="application/json")
    return f"gs://{REPORT_BUCKET}/{filename}"


def main() -> int:
    if not PARENT_FOLDER_ID:
        print("PARENT_FOLDER_ID environment variable is required", file=sys.stderr)
        return 2

    projects = list_projects_under_folder(PARENT_FOLDER_ID)
    results = [scan_project(p) for p in projects]

    report = {
        "scanned_at": datetime.now(timezone.utc).isoformat(),
        "folder_id": PARENT_FOLDER_ID,
        "projects_scanned": len(results),
        "non_compliant_count": sum(1 for r in results if not r["compliant"]),
        "results": results,
    }

    report_path = write_report(report)
    print(f"Scan complete. {report['non_compliant_count']} of {report['projects_scanned']} "
          f"projects non compliant. Report written to {report_path}")

    return 1 if report["non_compliant_count"] > 0 else 0


if __name__ == "__main__":
    sys.exit(main())
