#!/usr/bin/env bash
# Start the image and check each endpoint answers correctly.
set -euo pipefail

IMAGE="${1:?usage: scripts/smoke_test.sh <image>}"
URL="http://127.0.0.1:18080"

docker run -d --rm --name smoke -p 18080:8000 "$IMAGE" >/dev/null
trap 'docker stop smoke >/dev/null' EXIT

# Wait up to 15 s for the server to start.
for _ in $(seq 30); do curl -fs "$URL/health" >/dev/null && break; sleep 0.5; done

# FOCUS: any failed check exits non-zero and fails the job.
curl -fs "$URL/health" | grep -q '"status":"ok"'
curl -fs "$URL/api/version" | grep -q '"name":"api-cicd-workflows"'
curl -fs -X POST "$URL/api/score" -H 'Content-Type: application/json' \
  -d '{"message":"critical outage"}' | grep -q '"priority":"high"'

echo "Smoke test passed: $IMAGE"
