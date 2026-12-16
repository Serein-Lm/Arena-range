#!/usr/bin/env bash
# Unified ECS crash-recovery supervisor for asi-chengheng
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXPECTED_SERVICES=12
while true; do
  if PS_OUT="$(docker compose --project-name "arena-asi-chengheng" -f "${SCRIPT_DIR}/docker-compose.yml" \
    ps --status running --quiet 2>/dev/null)"; then
    RUNNING_COUNT="$(printf '%s\n' "${PS_OUT}" | awk 'NF {c++} END {print c+0}')"
  else
    RUNNING_COUNT=0
  fi
  if [[ "${RUNNING_COUNT}" -lt "${EXPECTED_SERVICES}" ]]; then
    docker compose --project-name "arena-asi-chengheng" --env-file "${SCRIPT_DIR}/.runtime-flags.env" \
      -f "${SCRIPT_DIR}/docker-compose.yml" up -d --no-build --pull never || true
  fi
  sleep 10
done
