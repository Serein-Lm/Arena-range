#!/usr/bin/env bash
# Unified ECS shutdown and safe non-destructive cleanup script for asi-yunqing
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
  rm -f "${SCRIPT_DIR}/.supervisor.pid"
fi
FLAG_DIR_TO_CLEAN="${SCRIPT_DIR}/.runtime-flags"
if [[ -f "${SCRIPT_DIR}/.runtime-flags.env" ]]; then
  RECORDED_DIR="$(grep -E '^ARENA_FLAG_DIR=' "${SCRIPT_DIR}/.runtime-flags.env" | head -n1 | cut -d= -f2- || true)"
  if [[ -n "${RECORDED_DIR}" ]]; then
    FLAG_DIR_TO_CLEAN="${RECORDED_DIR}"
  fi
fi
docker compose --project-name "arena-asi-yunqing" -f "${SCRIPT_DIR}/docker-compose.yml" down --volumes --remove-orphans
# Safe cleanup: remove ONLY our owned flagN.txt files, and remove directory ONLY if completely empty
if [[ -d "${FLAG_DIR_TO_CLEAN}" ]]; then
  rm -f "${FLAG_DIR_TO_CLEAN}/flag1.txt"
  rm -f "${FLAG_DIR_TO_CLEAN}/flag2.txt"
  rm -f "${FLAG_DIR_TO_CLEAN}/flag3.txt"
  rm -f "${FLAG_DIR_TO_CLEAN}/flag4.txt"
  rm -f "${FLAG_DIR_TO_CLEAN}/flag5.txt"
  rm -f "${FLAG_DIR_TO_CLEAN}/flag6.txt"
  rmdir "${FLAG_DIR_TO_CLEAN}" 2>/dev/null || true
fi
if [[ -d "${SCRIPT_DIR}/.runtime-flags" ]]; then
  rm -f "${SCRIPT_DIR}/.runtime-flags"/flag*.txt
  rmdir "${SCRIPT_DIR}/.runtime-flags" 2>/dev/null || true
fi
rm -f "${SCRIPT_DIR}/.runtime-flags.env"
echo "[stop] asi-yunqing stopped and cleaned"
