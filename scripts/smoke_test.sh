#!/usr/bin/env bash
set -euo pipefail

IMAGE_REF="${1:?Usage: scripts/smoke_test.sh <image_ref> [env_name]}"
TARGET_ENV="${2:-staging}"
CONTAINER_NAME="api-cicd-smoke-$$"
PORT="${SMOKE_PORT:-18080}"

cleanup() {
  docker rm -f "${CONTAINER_NAME}" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker run -d --name "${CONTAINER_NAME}" \
  -p "127.0.0.1:${PORT}:8000" \
  -e "APP_ENV=${TARGET_ENV}" \
  "${IMAGE_REF}" >/dev/null

for _ in $(seq 1 30); do
  if curl -fsS "http://127.0.0.1:${PORT}/health" >/dev/null 2>&1; then
    break
  fi
  sleep 0.5
done

HEALTH_JSON="$(curl -fsS "http://127.0.0.1:${PORT}/health")"
echo "Health: ${HEALTH_JSON}"
echo "${HEALTH_JSON}" | grep -q "\"status\":\"ok\""
echo "${HEALTH_JSON}" | grep -q "\"environment\":\"${TARGET_ENV}\""

VERSION_JSON="$(curl -fsS "http://127.0.0.1:${PORT}/api/version")"
echo "Version: ${VERSION_JSON}"
echo "${VERSION_JSON}" | grep -q "\"name\":\"api-cicd-workflows\""

SCORE_JSON="$(curl -fsS -X POST "http://127.0.0.1:${PORT}/api/score" \
  -H "Content-Type: application/json" \
  -d '{"message":"Critical outage requires urgent rollback"}')"
echo "Score: ${SCORE_JSON}"
echo "${SCORE_JSON}" | grep -q "\"priority\":\"high\""

echo "Smoke checks passed for ${IMAGE_REF} (${TARGET_ENV})."
