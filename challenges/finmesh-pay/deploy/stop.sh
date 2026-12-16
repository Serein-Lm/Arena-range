#!/usr/bin/env bash
# Unified ECS shutdown and cleanup script for finmesh-pay
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
  rm -f "${SCRIPT_DIR}/.supervisor.pid"
fi
docker compose --project-name "arena-finmesh-pay" -f "${SCRIPT_DIR}/docker-compose.yml" down --volumes --remove-orphans
rm -rf "${SCRIPT_DIR}/.runtime-flags" "${SCRIPT_DIR}/.runtime-flags.env"
echo "[stop] finmesh-pay stopped and cleaned"
