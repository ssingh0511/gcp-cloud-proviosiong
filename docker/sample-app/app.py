"""
Minimal sample workload used to demonstrate the platform end to end:
container built by Docker, pushed to Artifact Registry, deployed to GKE,
and using Workload Identity to prove it can reach GCP APIs without a
downloaded service account key.
"""

from flask import Flask, jsonify
import google.auth

app = Flask(__name__)


@app.route("/healthz")
def healthz():
    return jsonify(status="ok")


@app.route("/whoami")
def whoami():
    """Confirms the pod is authenticating via Workload Identity rather than
    a mounted key file, by reading the credentials GCP client libraries
    pick up automatically inside GKE.
    """
    credentials, project = google.auth.default()
    return jsonify(
        project=project,
        credential_type=type(credentials).__name__,
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
