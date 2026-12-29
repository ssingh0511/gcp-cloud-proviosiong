"""
Provisioning request handler.

An HTTP triggered Cloud Function that acts as the front door for the project
factory. A stakeholder (e.g. a course coordinator) submits a request; this
function validates it, enforces naming and budget guardrails, writes the
request as a new entry to the units configuration in Cloud Storage, and
publishes a Pub/Sub message that a Cloud Build pipeline listens on to run
terraform apply.

This keeps the actual GCP credentials and terraform execution out of the
publicly reachable function, the function only validates and queues work.
"""

import json
import re
import uuid
from datetime import datetime, timezone

import functions_framework
from google.cloud import pubsub_v1, storage

PROJECT_ID_PATTERN = re.compile(r"^[a-z][a-z0-9-]{4,28}[a-z0-9]$")
MAX_BUDGET_AUD = 500
TOPIC_NAME = "projects/{project}/topics/provisioning-requests"
UNITS_BUCKET = "provisioning-requests-queue"

ALLOWED_FOLDER_TYPES = {"student", "course", "department"}


class ValidationError(Exception):
    pass


def validate_request(payload: dict) -> dict:
    """Validate an incoming provisioning request payload.

    Raises ValidationError with a human readable message on any failure.
    Returns a normalised request dict on success.
    """
    required_fields = ["requester", "unit_type", "unit_name", "monthly_budget_amount"]
    missing = [f for f in required_fields if f not in payload]
    if missing:
        raise ValidationError(f"Missing required fields: {', '.join(missing)}")

    unit_type = payload["unit_type"].lower()
    if unit_type not in ALLOWED_FOLDER_TYPES:
        raise ValidationError(
            f"unit_type must be one of {sorted(ALLOWED_FOLDER_TYPES)}, got '{unit_type}'"
        )

    slug = re.sub(r"[^a-z0-9-]", "-", payload["unit_name"].lower()).strip("-")
    project_id = f"{unit_type}-{slug}-{uuid.uuid4().hex[:6]}"

    if not PROJECT_ID_PATTERN.match(project_id):
        raise ValidationError(f"Generated project id '{project_id}' is not a valid GCP project id")

    budget = payload["monthly_budget_amount"]
    if not isinstance(budget, (int, float)) or budget <= 0:
        raise ValidationError("monthly_budget_amount must be a positive number")
    if budget > MAX_BUDGET_AUD:
        raise ValidationError(
            f"Requested budget {budget} exceeds the self service cap of {MAX_BUDGET_AUD} AUD. "
            "Larger requests must go through the manual approval process."
        )

    return {
        "project_id": project_id,
        "display_name": payload["unit_name"],
        "unit_type": unit_type,
        "requester": payload["requester"],
        "monthly_budget_amount": budget,
        "requested_at": datetime.now(timezone.utc).isoformat(),
    }


def queue_for_provisioning(request: dict) -> None:
    """Write the validated request to the pending queue in Cloud Storage
    and publish a Pub/Sub notification so the Terraform apply pipeline
    picks it up.
    """
    client = storage.Client()
    bucket = client.bucket(UNITS_BUCKET)
    blob = bucket.blob(f"pending/{request['project_id']}.json")
    blob.upload_from_string(json.dumps(request, indent=2), content_type="application/json")

    publisher = pubsub_v1.PublisherClient()
    topic_path = TOPIC_NAME.format(project=client.project)
    publisher.publish(topic_path, json.dumps(request).encode("utf-8"))


@functions_framework.http
def handle_provisioning_request(request):
    """HTTP entry point.

    Expects a JSON body of the form:
    {
      "requester": "jane.doe@deakin.edu.au",
      "unit_type": "student" | "course" | "department",
      "unit_name": "cs101",
      "monthly_budget_amount": 20
    }
    """
    if request.method != "POST":
        return {"error": "Only POST is supported"}, 405

    payload = request.get_json(silent=True)
    if payload is None:
        return {"error": "Request body must be valid JSON"}, 400

    try:
        validated = validate_request(payload)
    except ValidationError as exc:
        return {"error": str(exc)}, 400

    try:
        queue_for_provisioning(validated)
    except Exception as exc:  # pragma: no cover - infrastructure failure path
        return {"error": f"Failed to queue provisioning request: {exc}"}, 500

    return {
        "status": "queued",
        "project_id": validated["project_id"],
        "message": "Request accepted. Provisioning will run on the next pipeline cycle.",
    }, 202
