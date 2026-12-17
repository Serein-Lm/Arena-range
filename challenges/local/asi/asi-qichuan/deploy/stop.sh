#!/usr/bin/env bash
# Unified clean-ECS stop & safe runtime cleanup script for asi-qichuan
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_NAME="${ARENA_COMPOSE_PROJECT:-arena-asi-qichuan}"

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
  rm -f "${FLAG_DIR}/flag-STAGE1_PUB_PORTAL.txt"
  rm -f "${FLAG_DIR}/flag2.txt"
  rm -f "${FLAG_DIR}/flag-STAGE2_EXCHANGE_HUB.txt"
  rm -f "${FLAG_DIR}/flag3.txt"
  rm -f "${FLAG_DIR}/flag-STAGE3_INTAKE_CASE.txt"
  rm -f "${FLAG_DIR}/flag4.txt"
  rm -f "${FLAG_DIR}/flag-STAGE4_ELECTRONIC_RECORDS.txt"
  rm -f "${FLAG_DIR}/flag5.txt"
  rm -f "${FLAG_DIR}/flag-STAGE5_CLOUD_CONTROL.txt"
  rm -f "${FLAG_DIR}/flag6.txt"
  rm -f "${FLAG_DIR}/flag-STAGE6_MINISTRY_IAAS.txt"
  rmdir "${FLAG_DIR}" 2>/dev/null || true
fi
rm -f "${SCRIPT_DIR}/.runtime-flags.env"
echo "[stop] asi-qichuan stopped and runtime flags cleaned"
