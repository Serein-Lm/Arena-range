#!/usr/bin/env bash
# Unified ECS healthcheck for asi-shanque: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-asi-shanque" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19531), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19531 (edge01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19532), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19532 (shop01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19533), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19533 (ads01) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-asi-shanque" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "edge01" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: asi-shanque ports [19531/tcp, 19532/tcp, 19533/tcp] healthy and outbound internet blocked"
