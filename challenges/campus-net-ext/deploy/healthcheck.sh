#!/usr/bin/env bash
# Unified ECS healthcheck for campus-net-ext: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-campus-net-ext" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19140), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19140 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19141), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19141 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19142), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19142 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19143), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19143 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19144), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19144 (gw-entry) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-campus-net-ext" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "fw-edge" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: campus-net-ext ports [19140/tcp, 19141/tcp, 19142/tcp, 19143/tcp, 19144/tcp] healthy and outbound internet blocked"
