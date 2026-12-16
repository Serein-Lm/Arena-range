#!/usr/bin/env bash
# Unified ECS healthcheck for campus-lab-oauth: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-campus-lab-oauth" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19190), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19190 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19191), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19191 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19192), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19192 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19193), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19193 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19194), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19194 (gw-entry) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-campus-lab-oauth" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "fw-edge" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: campus-lab-oauth ports [19190/tcp, 19191/tcp, 19192/tcp, 19193/tcp, 19194/tcp] healthy and outbound internet blocked"
