#!/usr/bin/env bash
# Unified ECS healthcheck for range-4: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-range-4" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 18239), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:18239 (gogs) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-range-4" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "gogs" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: range-4 ports [18239/tcp] healthy and outbound internet blocked"
