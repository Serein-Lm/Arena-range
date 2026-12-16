#!/usr/bin/env bash
# Unified ECS crash-recovery supervisor for portflow-harbor-vuln
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
while true; do
  if ! docker compose --project-name "arena-portflow-harbor-vuln" -f "${SCRIPT_DIR}/docker-compose.yml" \
    ps --status running --quiet | grep -q .; then
    docker compose --project-name "arena-portflow-harbor-vuln" -f "${SCRIPT_DIR}/docker-compose.yml" \
      up -d --no-build --pull never || true
  fi
  sleep 10
done
