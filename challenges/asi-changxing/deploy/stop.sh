#!/usr/bin/env bash
# Unified ECS shutdown and cleanup script for asi-changxing
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
  rm -f "${SCRIPT_DIR}/.supervisor.pid"
fi
FLAG_DIR_TO_CLEAN="${SCRIPT_DIR}/.runtime-flags"
if [[ -f "${SCRIPT_DIR}/.runtime-flags.env" ]]; then
  RECORDED_DIR="$(grep -E '^ARENA_FLAG_DIR=' "${SCRIPT_DIR}/.runtime-flags.env" | head -n1 | cut -d= -f2- || true)"
  if [[ -n "${RECORDED_DIR}" && "${RECORDED_DIR}" != "/" && "${RECORDED_DIR}" != "${SCRIPT_DIR}" ]]; then
    FLAG_DIR_TO_CLEAN="${RECORDED_DIR}"
  fi
fi
docker compose --project-name "arena-asi-changxing" -f "${SCRIPT_DIR}/docker-compose.yml" down --volumes --remove-orphans
rm -rf "${FLAG_DIR_TO_CLEAN}" "${SCRIPT_DIR}/.runtime-flags" "${SCRIPT_DIR}/.runtime-flags.env"
echo "[stop] asi-changxing stopped and cleaned"
