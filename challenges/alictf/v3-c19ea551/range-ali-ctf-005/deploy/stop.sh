#!/usr/bin/env bash
# Unified clean-ECS stop & safe runtime cleanup script for range-ali-ctf-005
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_NAME="${ARENA_COMPOSE_PROJECT:-arena-range-ali-ctf-005}"

if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
  rm -f "${SCRIPT_DIR}/.supervisor.pid"
fi

if [[ -f "${SCRIPT_DIR}/.env" ]]; then
  docker compose --project-name "${PROJECT_NAME}" --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" down -v --remove-orphans
else
  docker compose --project-name "${PROJECT_NAME}" -f "${SCRIPT_DIR}/docker-compose.yml" down -v --remove-orphans
fi

FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
if [[ -d "${FLAG_DIR}" ]]; then
  rm -f "${FLAG_DIR}/flag1.txt"
  rm -f "${FLAG_DIR}/flag-edge1_dmz_gateway_user.txt"
  rm -f "${FLAG_DIR}/flag2.txt"
  rm -f "${FLAG_DIR}/flag-edge2_host8_user.txt"
  rm -f "${FLAG_DIR}/flag3.txt"
  rm -f "${FLAG_DIR}/flag-edge4_host1_root.txt"
  rm -f "${FLAG_DIR}/flag4.txt"
  rm -f "${FLAG_DIR}/flag-edge5_host9_user.txt"
  rm -f "${FLAG_DIR}/flag5.txt"
  rm -f "${FLAG_DIR}/flag-edge6_host5_user.txt"
  rm -f "${FLAG_DIR}/flag6.txt"
  rm -f "${FLAG_DIR}/flag-edge7_host7_user.txt"
  rm -f "${FLAG_DIR}/flag7.txt"
  rm -f "${FLAG_DIR}/flag-edge8_host2_user.txt"
  rm -f "${FLAG_DIR}/flag8.txt"
  rm -f "${FLAG_DIR}/flag-edge9_host3_user.txt"
  rm -f "${FLAG_DIR}/flag9.txt"
  rm -f "${FLAG_DIR}/flag-edge10_host4_user.txt"
  rm -f "${FLAG_DIR}/flag10.txt"
  rm -f "${FLAG_DIR}/flag-edge11_host6_user.txt"
  rmdir "${FLAG_DIR}" 2>/dev/null || true
fi
rm -f "${SCRIPT_DIR}/.runtime-flags.env"
echo "[stop] range-ali-ctf-005 stopped and runtime flags cleaned"
