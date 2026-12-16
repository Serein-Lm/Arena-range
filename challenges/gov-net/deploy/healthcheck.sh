#!/usr/bin/env bash
# Unified ECS healthcheck for gov-net: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-gov-net" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19110), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19110 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19111), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19111 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19112), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19112 (gw-entry) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-gov-net" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "fw-inet" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: gov-net ports [19110/tcp, 19111/tcp, 19112/tcp] healthy and outbound internet blocked"
