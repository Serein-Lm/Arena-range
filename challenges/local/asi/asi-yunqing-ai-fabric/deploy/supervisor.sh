#!/usr/bin/env bash
# Background supervisor: periodically re-verify health and revive the stack if degraded.
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-yunqing-ai-fabric}"
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

while true; do
  sleep 25
  if ! bash "${SCRIPT_DIR}/healthcheck.sh" >/dev/null 2>&1; then
    echo "[supervisor] healthcheck degraded -> docker compose up -d" >&2
    docker compose --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" up -d >/dev/null 2>&1 || true
  fi
done