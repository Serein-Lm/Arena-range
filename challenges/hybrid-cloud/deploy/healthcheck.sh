#!/usr/bin/env bash
# Unified ECS healthcheck for hybrid-cloud: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-hybrid-cloud" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19120), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19120 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19121), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19121 (api-public) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19122), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19122 (oss-public) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-hybrid-cloud" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "fw-idc" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: hybrid-cloud ports [19120/tcp, 19121/tcp, 19122/tcp] healthy and outbound internet blocked"
