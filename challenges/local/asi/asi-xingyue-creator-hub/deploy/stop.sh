#!/usr/bin/env bash
# Unified clean-ECS stop & safe runtime cleanup script for asi-xingyue-creator-hub
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-xingyue-creator-hub}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_NAME="${COMPOSE_PROJECT_NAME}"

if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  SUP_PID="$(cat "${SCRIPT_DIR}/.supervisor.pid" || true)"
  if [[ -n "${SUP_PID}" ]]; then
    kill "${SUP_PID}" 2>/dev/null || true
    for _ in 1 2 3 4 5; do
      kill -0 "${SUP_PID}" 2>/dev/null || break
      sleep 0.2
    done
    kill -9 "${SUP_PID}" 2>/dev/null || true
  fi
  rm -f "${SCRIPT_DIR}/.supervisor.pid"
fi

if [[ -f "${SCRIPT_DIR}/.env" ]]; then
  docker compose --project-name "${PROJECT_NAME}" --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" down -v --remove-orphans
else
  docker compose --project-name "${PROJECT_NAME}" -f "${SCRIPT_DIR}/docker-compose.yml" down -v --remove-orphans
fi

FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
if [[ -d "${FLAG_DIR}" ]]; then
  rm -f "${FLAG_DIR}/flag1.txt" "${FLAG_DIR}/flag2.txt" "${FLAG_DIR}/flag3.txt" "${FLAG_DIR}/flag4.txt" "${FLAG_DIR}/flag5.txt"
  rm -f "${FLAG_DIR}/flag-STAGE1_STUDIO_RUNTIME.txt" "${FLAG_DIR}/flag-STAGE2_MEDIA_MOUNT.txt" "${FLAG_DIR}/flag-STAGE3_OMS_SETTLEMENT.txt" "${FLAG_DIR}/flag-STAGE4_OPS_APPROVAL.txt" "${FLAG_DIR}/flag-STAGE5_VAULT_LEDGER.txt"
  rmdir "${FLAG_DIR}" 2>/dev/null || true
fi
rm -f "${SCRIPT_DIR}/.runtime-flags.env"
rm -f "${SCRIPT_DIR}/.env"
echo "[stop] asi-xingyue-creator-hub stopped and runtime flags cleaned"
