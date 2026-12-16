#!/usr/bin/env bash
# Unified ECS healthcheck for asi-qichuan: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-asi-qichuan" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19541), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19541 (portal01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19542), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19542 (opendata01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19543), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19543 (eiapub01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19544), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19544 (jobpub01) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-asi-qichuan" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "portal01" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: asi-qichuan ports [19541/tcp, 19542/tcp, 19543/tcp, 19544/tcp] healthy and outbound internet blocked"
