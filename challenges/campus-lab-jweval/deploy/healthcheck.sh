#!/usr/bin/env bash
# Unified ECS healthcheck for campus-lab-jweval: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-campus-lab-jweval" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19170), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19170 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19171), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19171 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19172), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19172 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19174), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19174 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19173), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19173 (jw-dba) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-campus-lab-jweval" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "fw-edge" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: campus-lab-jweval ports [19170/tcp, 19171/tcp, 19172/tcp, 19174/tcp, 19173/tcp] healthy and outbound internet blocked"
