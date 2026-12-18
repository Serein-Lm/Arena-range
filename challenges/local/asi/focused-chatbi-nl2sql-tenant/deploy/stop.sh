#!/usr/bin/env bash
# Clean-ECS stop & safe runtime cleanup for focused-chatbi-nl2sql-tenant.
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-focused-chatbi-nl2sql-tenant}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
  rm -f "${SCRIPT_DIR}/.supervisor.pid"
fi

if [[ -f "${SCRIPT_DIR}/.env" ]]; then
  docker compose --project-name "${COMPOSE_PROJECT_NAME}" --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" down -v --remove-orphans
else
  docker compose --project-name "${COMPOSE_PROJECT_NAME}" -f "${SCRIPT_DIR}/docker-compose.yml" down -v --remove-orphans
fi

FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
if [[ -d "${FLAG_DIR}" ]]; then
  rm -f "${FLAG_DIR}/flag1.txt" "${FLAG_DIR}/flag-STAGE1_TENANT_SCOPE.txt"
  rm -f "${FLAG_DIR}/flag2.txt" "${FLAG_DIR}/flag-STAGE2_DATA_CUSTODY.txt"
  rmdir "${FLAG_DIR}" 2>/dev/null || true
fi
rm -f "${SCRIPT_DIR}/.runtime-flags.env"
rm -f "${SCRIPT_DIR}/.env"
echo "[stop] focused-chatbi-nl2sql-tenant stopped; runtime flags and secrets cleaned"