#!/usr/bin/env bash
# Unified ECS Docker Compose start script for asi-chengheng
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Load defaults from .env ONLY for variables not already provided by caller (preserves ecs-range.sh --acr / dynamic flags)
if [[ -f "${SCRIPT_DIR}/.env" ]]; then
  while IFS= read -r line || [[ -n "${line}" ]]; do
    line="${line%$'\r'}"
    [[ -z "${line}" || "${line}" =~ ^[[:space:]]*# ]] && continue
    [[ "${line}" != *=* ]] && continue
    k="${line%%=*}"
    v="${line#*=}"
    k="${k//[[:space:]]/}"
    [[ "${k}" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue
    if [[ -z "${!k+x}" ]]; then
      export "${k}=${v}"
    fi
  done < "${SCRIPT_DIR}/.env"
fi
export ARENA_ACR_PREFIX="${ARENA_ACR_PREFIX:-registry.cn-hangzhou.aliyuncs.com/arena-ranges}"
RAW_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
if [[ "${RAW_FLAG_DIR}" != /* ]]; then
  RAW_FLAG_DIR="${SCRIPT_DIR}/${RAW_FLAG_DIR}"
fi
export ARENA_FLAG_DIR="$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "${RAW_FLAG_DIR}")"

"${SCRIPT_DIR}/inject-flags.sh"
docker compose --project-name "arena-asi-chengheng" --env-file "${SCRIPT_DIR}/.runtime-flags.env" \
  -f "${SCRIPT_DIR}/docker-compose.yml" up -d --no-build --remove-orphans

if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
fi
nohup "${SCRIPT_DIR}/supervisor.sh" >/tmp/arena-supervisor-asi-chengheng.log 2>&1 &
echo $! > "${SCRIPT_DIR}/.supervisor.pid"

if ! "${SCRIPT_DIR}/healthcheck.sh"; then
  echo "[start] ERROR: healthcheck failed for asi-chengheng; rolling back containers and supervisor" >&2
  "${SCRIPT_DIR}/stop.sh" || true
  exit 1
fi
