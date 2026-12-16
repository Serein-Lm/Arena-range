#!/usr/bin/env bash
# Unified ECS healthcheck for campus-net: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-campus-net" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19100), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19100 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19101), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19101 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19102), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19102 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19103), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19103 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19104), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19104 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19105), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19105 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19106), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19106 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19107), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19107 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19108), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19108 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19109), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19109 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19115), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19115 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19116), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19116 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19117), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19117 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19118), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19118 (gw-entry) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19444), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19444 (gw-entry) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-campus-net" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "fw-edge" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: campus-net ports [19100/tcp, 19101/tcp, 19102/tcp, 19103/tcp, 19104/tcp, 19105/tcp, 19106/tcp, 19107/tcp, 19108/tcp, 19109/tcp, 19115/tcp, 19116/tcp, 19117/tcp, 19118/tcp, 19444/tcp] healthy and outbound internet blocked"
