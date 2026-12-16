#!/usr/bin/env bash
# Unified ECS healthcheck for campus-lab-dbops: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-campus-lab-dbops" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19180), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19180 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19181), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19181 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19182), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19182 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19184), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19184 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19183), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19183 (bastion) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-campus-lab-dbops" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "fw-edge" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: campus-lab-dbops ports [19180/tcp, 19181/tcp, 19182/tcp, 19184/tcp, 19183/tcp] healthy and outbound internet blocked"
