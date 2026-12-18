#!/usr/bin/env bash
# Unified container watchdog for asi-xingyue-creator-hub
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-xingyue-creator-hub}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_NAME="${COMPOSE_PROJECT_NAME}"
INTERVAL="${ARENA_SUPERVISOR_INTERVAL:-30}"

STOP=0
trap 'STOP=1' TERM INT
while [[ "${STOP}" == "0" ]]; do
  if ! "${SCRIPT_DIR}/healthcheck.sh" >/dev/null 2>&1; then
    echo "[supervisor] $(date -u +%FT%TZ) recovering asi-xingyue-creator-hub (project=${PROJECT_NAME})"
    if [[ -f "${SCRIPT_DIR}/.env" ]]; then
      docker compose --project-name "${PROJECT_NAME}" --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" up -d || true
    else
      docker compose --project-name "${PROJECT_NAME}" -f "${SCRIPT_DIR}/docker-compose.yml" up -d || true
    fi
  fi
  sleep "${INTERVAL}" &
  wait $! 2>/dev/null || true
done
exit 0
