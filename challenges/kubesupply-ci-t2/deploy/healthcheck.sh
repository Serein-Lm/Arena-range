#!/usr/bin/env bash
# Unified ECS healthcheck for kubesupply-ci-t2: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-kubesupply-ci-t2" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 18228), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:18228 (entry-app) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-kubesupply-ci-t2" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "entry-app" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: kubesupply-ci-t2 ports [18228/tcp] healthy and outbound internet blocked"
