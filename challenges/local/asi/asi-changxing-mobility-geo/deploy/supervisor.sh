#!/usr/bin/env bash
# Unified container watchdog for asi-changxing-mobility-geo
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-changxing-mobility-geo}"
INTERVAL="${ARENA_SUPERVISOR_INTERVAL:-30}"

while true; do
  if ! "${SCRIPT_DIR}/healthcheck.sh" >/dev/null 2>&1; then
    echo "[supervisor] $(date -u +%FT%TZ) recovering asi-changxing-mobility-geo (project=${COMPOSE_PROJECT_NAME})"
    if [[ -f "${SCRIPT_DIR}/.env" ]]; then
      docker compose --project-name "${COMPOSE_PROJECT_NAME}" --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" up -d || true
    else
      docker compose --project-name "${COMPOSE_PROJECT_NAME}" -f "${SCRIPT_DIR}/docker-compose.yml" up -d || true
    fi
  fi
  sleep "${INTERVAL}"
done