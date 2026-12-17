#!/usr/bin/env bash
# Unified clean-ECS startup script for azureassassinalliancectf-2023-rev-qemu-playground-1 (arena-ecs-compose/1)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_NAME="${ARENA_COMPOSE_PROJECT:-arena-azureassassinalliancectf-2023-rev-qemu-playground-1}"

# Preserve caller env precedence; only load unset defaults from .env
if [[ -f "${SCRIPT_DIR}/.env" ]]; then
  while IFS= read -r line || [[ -n "${line}" ]]; do
    line="${line%$'\r'}"
    [[ -z "${line}" || "${line}" == \#* || "${line}" != *=* ]] && continue
    k="${line%%=*}"
    v="${line#*=}"
    if [[ -z "${!k+x}" ]]; then
      export "${k}=${v}"
    fi
  done < "${SCRIPT_DIR}/.env"
fi

"${SCRIPT_DIR}/inject-flags.sh"
docker compose --project-name "${PROJECT_NAME}" --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" up -d

if [[ "${ARENA_NO_SUPERVISOR:-0}" != "1" ]]; then
  if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
    kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
    rm -f "${SCRIPT_DIR}/.supervisor.pid"
  fi
  nohup "${SCRIPT_DIR}/supervisor.sh" >/tmp/arena-supervisor-azureassassinalliancectf-2023-rev-qemu-playground-1.log 2>&1 &
  echo $! > "${SCRIPT_DIR}/.supervisor.pid"
fi

WAIT_SEC="${ARENA_HEALTH_WAIT_SEC:-45}"
DEADLINE=$((SECONDS + WAIT_SEC))
while true; do
  if "${SCRIPT_DIR}/healthcheck.sh"; then
    echo "[start] azureassassinalliancectf-2023-rev-qemu-playground-1 is UP and verified healthy (project=${PROJECT_NAME})"
    exit 0
  fi
  if (( SECONDS >= DEADLINE )); then
    echo "[start] ERROR: azureassassinalliancectf-2023-rev-qemu-playground-1 failed healthcheck after ${WAIT_SEC}s" >&2
    exit 1
  fi
  sleep 2
done
