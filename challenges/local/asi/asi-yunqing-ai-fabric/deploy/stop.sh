#!/usr/bin/env bash
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-yunqing-ai-fabric}"
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
  rm -f "${SCRIPT_DIR}/.supervisor.pid"
fi

docker compose --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" down --remove-orphans 2>/dev/null \
  || docker compose -f "${SCRIPT_DIR}/docker-compose.yml" down --remove-orphans

# Clean ephemeral deployment secrets and runtime flag material so no real keys or
# flag tokens remain in the bundle directory after teardown.
rm -f "${SCRIPT_DIR}/.env"
rm -rf "${SCRIPT_DIR}/.runtime-flags"
FLAG_DIR="${ARENA_FLAG_DIR:-}"
if [[ -n "${FLAG_DIR}" && "${FLAG_DIR}" != "/" && "${FLAG_DIR}" != "." && "${FLAG_DIR}" != ".." && "${FLAG_DIR}" != "${HOME}" ]]; then
  rm -rf "${FLAG_DIR}"
fi
echo "[stop] asi-yunqing-ai-fabric stopped (project=${COMPOSE_PROJECT_NAME}); ephemeral .env/.runtime-flags cleaned"