#!/usr/bin/env bash
# Unified clean-ECS stop & safe runtime cleanup script for asi-xinglan-commerce-cloud
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-xinglan-commerce-cloud}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_NAME="${COMPOSE_PROJECT_NAME}"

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
  rm -f "${FLAG_DIR}"/flag1.txt "${FLAG_DIR}"/flag2.txt "${FLAG_DIR}"/flag3.txt "${FLAG_DIR}"/flag4.txt "${FLAG_DIR}"/flag5.txt
  rm -f "${FLAG_DIR}"/flag-STAGE1_DMZ_PORTAL.txt "${FLAG_DIR}"/flag-STAGE2_RETAIL_OMS.txt "${FLAG_DIR}"/flag-STAGE3_CLOUD_CTL.txt
  rm -f "${FLAG_DIR}"/flag-STAGE4_HQ_OFFICE.txt "${FLAG_DIR}"/flag-STAGE5_TRADE_DB.txt
  rmdir "${FLAG_DIR}" 2>/dev/null || true
fi
rm -f "${SCRIPT_DIR}/.runtime-flags.env"
rm -f "${SCRIPT_DIR}/.env"
echo "[stop] asi-xinglan-commerce-cloud stopped and runtime flags cleaned"
