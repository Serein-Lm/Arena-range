#!/usr/bin/env bash
# Unified ECS crash-recovery supervisor for asi-changxing
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXPECTED_SERVICES=11
while true; do
  RUNNING_COUNT="$(docker compose --project-name "arena-asi-changxing" -f "${SCRIPT_DIR}/docker-compose.yml" \
    ps --status running --quiet 2>/dev/null | wc -l | tr -d ' ')"
  if [[ -z "${RUNNING_COUNT}" || "${RUNNING_COUNT}" -lt "${EXPECTED_SERVICES}" ]]; then
    docker compose --project-name "arena-asi-changxing" --env-file "${SCRIPT_DIR}/.runtime-flags.env" \
      -f "${SCRIPT_DIR}/docker-compose.yml" up -d --no-build --pull never || true
  fi
  sleep 10
done
