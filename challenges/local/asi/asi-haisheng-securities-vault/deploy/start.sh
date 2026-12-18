#!/usr/bin/env bash
# Unified clean-ECS startup script for asi-haisheng-securities-vault (arena-ecs-compose/1)
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-haisheng-securities-vault}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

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
docker compose --project-name "${COMPOSE_PROJECT_NAME}" --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" up -d

if [[ "${ARENA_NO_SUPERVISOR:-0}" != "1" ]]; then
  if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
    kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
    rm -f "${SCRIPT_DIR}/.supervisor.pid"
  fi
  nohup "${SCRIPT_DIR}/supervisor.sh" >/tmp/arena-supervisor-asi-haisheng-securities-vault.log 2>&1 &
  echo $! > "${SCRIPT_DIR}/.supervisor.pid"
fi

WAIT_SEC="${ARENA_HEALTH_WAIT_SEC:-120}"
DEADLINE=$((SECONDS + WAIT_SEC))
while true; do
  if "${SCRIPT_DIR}/healthcheck.sh"; then
    echo "[start] asi-haisheng-securities-vault is UP and verified healthy (project=${COMPOSE_PROJECT_NAME})"
    exit 0
  fi
  if (( SECONDS >= DEADLINE )); then
    echo "[start] ERROR: asi-haisheng-securities-vault failed healthcheck after ${WAIT_SEC}s" >&2
    exit 1
  fi
  sleep 3
done