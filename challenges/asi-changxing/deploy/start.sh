#!/usr/bin/env bash
# Unified ECS Docker Compose start script for asi-changxing
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "${SCRIPT_DIR}/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "${SCRIPT_DIR}/.env"
  set +a
fi
export ARENA_ACR_PREFIX="${ARENA_ACR_PREFIX:-registry.cn-hangzhou.aliyuncs.com/arena-ranges}"
RAW_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
if [[ "${RAW_FLAG_DIR}" != /* ]]; then
  RAW_FLAG_DIR="${SCRIPT_DIR}/${RAW_FLAG_DIR}"
fi
export ARENA_FLAG_DIR="$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "${RAW_FLAG_DIR}")"

"${SCRIPT_DIR}/inject-flags.sh"
docker compose --project-name "arena-asi-changxing" --env-file "${SCRIPT_DIR}/.runtime-flags.env" \
  -f "${SCRIPT_DIR}/docker-compose.yml" up -d --no-build --remove-orphans

if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
fi
nohup "${SCRIPT_DIR}/supervisor.sh" >/tmp/arena-supervisor-asi-changxing.log 2>&1 &
echo $! > "${SCRIPT_DIR}/.supervisor.pid"

"${SCRIPT_DIR}/healthcheck.sh"
