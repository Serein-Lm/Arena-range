#!/usr/bin/env bash
# Unified clean-ECS stop & safe runtime cleanup script for asi-changxing-mobility-geo
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-changxing-mobility-geo}"

if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
  kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
  rm -f "${SCRIPT_DIR}/.supervisor.pid"
fi

if [[ -f "${SCRIPT_DIR}/.env" ]]; then
  docker compose --project-name "${COMPOSE_PROJECT_NAME}" --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" down -v --remove-orphans
else
  docker compose --project-name "${COMPOSE_PROJECT_NAME}" -f "${SCRIPT_DIR}/docker-compose.yml" down -v --remove-orphans
fi

FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
if [[ -d "${FLAG_DIR}" ]]; then
  for n in 1 2 4 5; do
    rm -f "${FLAG_DIR}/flag${n}.txt"
  done
  rm -f "${FLAG_DIR}/flag-STAGE1_MOBILITY_APP.txt" \
        "${FLAG_DIR}/flag-STAGE2_DISPATCH_GEO.txt" \
        "${FLAG_DIR}/flag-STAGE4_CORP_BILLING.txt" \
        "${FLAG_DIR}/flag-STAGE5_SETTLEMENT_VAULT.txt"
  rmdir "${FLAG_DIR}" 2>/dev/null || true
fi
# Keep the delivered bundle free of runtime secrets/state.
rm -f "${SCRIPT_DIR}/.runtime-flags.env" "${SCRIPT_DIR}/.env"
echo "[stop] asi-changxing-mobility-geo stopped and runtime flags cleaned"