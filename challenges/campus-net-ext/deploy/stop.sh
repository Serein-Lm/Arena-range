#!/usr/bin/env bash
# Unified ECS shutdown and cleanup script for campus-net-ext
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
  rm -f "${SCRIPT_DIR}/.supervisor.pid"
fi
docker compose --project-name "arena-campus-net-ext" -f "${SCRIPT_DIR}/docker-compose.yml" down --volumes --remove-orphans
rm -rf "${SCRIPT_DIR}/.runtime-flags" "${SCRIPT_DIR}/.runtime-flags.env"
echo "[stop] campus-net-ext stopped and cleaned"
