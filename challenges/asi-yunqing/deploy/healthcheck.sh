#!/usr/bin/env bash
# Unified ECS healthcheck for asi-yunqing: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-asi-yunqing" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19511), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19511 (portal01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19512), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19512 (sso01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19513), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19513 (models01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19514), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19514 (infer01) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-asi-yunqing" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "portal01" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: asi-yunqing ports [19511/tcp, 19512/tcp, 19513/tcp, 19514/tcp] healthy and outbound internet blocked"
