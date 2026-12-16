#!/usr/bin/env bash
# Unified ECS Docker Compose start script for portflow-harbor-vuln
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ARENA_ACR_PREFIX="${ARENA_ACR_PREFIX:-registry.cn-hangzhou.aliyuncs.com/arena-ranges}"
export ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"

"${SCRIPT_DIR}/inject-flags.sh"
docker compose --project-name "arena-portflow-harbor-vuln" --env-file "${SCRIPT_DIR}/.runtime-flags.env" \
  -f "${SCRIPT_DIR}/docker-compose.yml" up -d --no-build --remove-orphans

if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
fi
nohup "${SCRIPT_DIR}/supervisor.sh" >/tmp/arena-supervisor-portflow-harbor-vuln.log 2>&1 &
echo $! > "${SCRIPT_DIR}/.supervisor.pid"

"${SCRIPT_DIR}/healthcheck.sh"
