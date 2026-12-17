#!/usr/bin/env bash
# Unified container watchdog for bsidestlvctf-2023-pwn-n0tes-revenge
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_NAME="${ARENA_COMPOSE_PROJECT:-arena-bsidestlvctf-2023-pwn-n0tes-revenge}"
INTERVAL="${ARENA_SUPERVISOR_INTERVAL:-30}"

while true; do
  if ! "${SCRIPT_DIR}/healthcheck.sh" >/dev/null 2>&1; then
    echo "[supervisor] $(date -u +%FT%TZ) recovering bsidestlvctf-2023-pwn-n0tes-revenge (project=${PROJECT_NAME})"
    if [[ -f "${SCRIPT_DIR}/.env" ]]; then
      docker compose --project-name "${PROJECT_NAME}" --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" up -d || true
    else
      docker compose --project-name "${PROJECT_NAME}" -f "${SCRIPT_DIR}/docker-compose.yml" up -d || true
    fi
  fi
  sleep "${INTERVAL}"
done
