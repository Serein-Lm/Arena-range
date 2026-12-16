#!/usr/bin/env bash
# Unified ECS healthcheck for campus-lab-alumni: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-campus-lab-alumni" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19160), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19160 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19161), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19161 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19162), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19162 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19163), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19163 (gw-entry) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-campus-lab-alumni" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "fw-edge" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: campus-lab-alumni ports [19160/tcp, 19161/tcp, 19162/tcp, 19163/tcp] healthy and outbound internet blocked"
