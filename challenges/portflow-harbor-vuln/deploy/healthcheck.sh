#!/usr/bin/env bash
# Unified ECS healthcheck for portflow-harbor-vuln: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-portflow-harbor-vuln" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 18841), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:18841 (gateway) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-portflow-harbor-vuln" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "iam" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: portflow-harbor-vuln ports [18841/tcp] healthy and outbound internet blocked"
