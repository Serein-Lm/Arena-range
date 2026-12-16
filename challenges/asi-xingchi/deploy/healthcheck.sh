#!/usr/bin/env bash
# Unified ECS healthcheck for asi-xingchi: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-asi-xingchi" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19521), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19521 (edge01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19522), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19522 (edge01) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-asi-xingchi" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "edge01" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: asi-xingchi ports [19521/tcp, 19522/tcp] healthy and outbound internet blocked"
