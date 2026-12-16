#!/usr/bin/env bash
# Unified ECS healthcheck for campus-lab-alumni-v2: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-campus-lab-alumni-v2" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19260), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19260 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19261), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19261 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19262), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19262 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19263), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19263 (gw-entry) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-campus-lab-alumni-v2" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "fw-edge" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: campus-lab-alumni-v2 ports [19260/tcp, 19261/tcp, 19262/tcp, 19263/tcp] healthy and outbound internet blocked"
