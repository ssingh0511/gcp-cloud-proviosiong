# Deliberately hand written rather than deployed via Buildpacks. Owning the
# Dockerfile is part of what this project needs to demonstrate, and Cloud
# Run Jobs (unlike the Buildpacks path for Cloud Functions) require it.

FROM python:3.12-slim AS builder

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

FROM python:3.12-slim

RUN useradd --create-home --uid 1000 scanner
WORKDIR /app

COPY --from=builder /install /usr/local
COPY main.py .

USER scanner

# No CMD-as-server here: this container runs once and exits, it doesn't
# bind a port or wait for requests. Cloud Run Jobs invoke the entrypoint
# directly and track its exit code.
ENTRYPOINT ["python", "main.py"]
