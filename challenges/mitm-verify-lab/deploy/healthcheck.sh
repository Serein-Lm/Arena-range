#!/usr/bin/env bash
# Unified ECS healthcheck for mitm-verify-lab: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-mitm-verify-lab" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 18233), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:18233 (entry-app) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-mitm-verify-lab" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "entry-app" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: mitm-verify-lab ports [18233/tcp] healthy and outbound internet blocked"
