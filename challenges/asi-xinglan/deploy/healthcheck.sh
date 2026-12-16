#!/usr/bin/env bash
# Unified ECS healthcheck for asi-xinglan: verifies 0.0.0.0 ports, running containers, and outbound internet block.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

docker compose --project-name "arena-asi-xinglan" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | grep -q .

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19501), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19501 (waf01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19502), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19502 (cdn01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19503), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19503 (cloudgw01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19504), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19504 (logigw01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19505), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19505 (b2bgw01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19506), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19506 (mailgw01) unreachable" >&2; exit 1; }

if docker compose --project-name "arena-asi-xinglan" -f "${SCRIPT_DIR}/docker-compose.yml" \
  exec -T "waf01" sh -c 'wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 || curl -fsS --max-time 2 http://1.1.1.1 >/dev/null 2>&1'; then
  echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked" >&2
  exit 1
fi
echo "[healthcheck] OK: asi-xinglan ports [19501/tcp, 19502/tcp, 19503/tcp, 19504/tcp, 19505/tcp, 19506/tcp] healthy and outbound internet blocked"
