#!/usr/bin/env bash
# Unified fail-closed ECS healthcheck for asi-qichuan:
#   1) Verifies ALL 25 containers are running (not merely >= 1),
#   2) Verifies all 0.0.0.0 exposed ports accept TCP connections,
#   3) Verifies outbound public internet egress is blocked on EVERY exposed entry container (fails closed on missing probe tool or exec failure).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXPECTED_SERVICES=25

RUNNING_COUNT="$(docker compose --project-name "arena-asi-qichuan" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet | wc -l | tr -d ' ')"
if [[ -z "${RUNNING_COUNT}" || "${RUNNING_COUNT}" -lt "${EXPECTED_SERVICES}" ]]; then
  echo "[healthcheck] ERROR: expected ${EXPECTED_SERVICES} running container(s), found ${RUNNING_COUNT:-0}" >&2
  exit 1
fi

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19541), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19541 (portal01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19542), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19542 (opendata01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19543), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19543 (eiapub01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19544), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19544 (jobpub01) unreachable" >&2; exit 1; }

for svc in "eiapub01" "jobpub01" "opendata01" "portal01"; do
  rc=0
  docker compose --project-name "arena-asi-qichuan" -f "${SCRIPT_DIR}/docker-compose.yml" \
    exec -T "${svc}" sh -c '
      if command -v python3 >/dev/null 2>&1; then
        python3 -c "import socket,sys; s=socket.socket(); s.settimeout(2); rc=s.connect_ex(("1.1.1.1",80)); s.close(); sys.exit(42 if rc==0 else 0)"
      elif command -v curl >/dev/null 2>&1; then
        curl -fsS --connect-timeout 2 --max-time 2 http://1.1.1.1 >/dev/null 2>&1 && exit 42 || exit 0
      elif command -v wget >/dev/null 2>&1; then
        wget -T 2 -qO- http://1.1.1.1 >/dev/null 2>&1 && exit 42 || exit 0
      else
        echo "missing egress probe binary (python3/curl/wget)" >&2
        exit 43
      fi
    ' || rc=$?
  if [[ "${rc}" -eq 42 ]]; then
    echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked on ${svc}" >&2
    exit 1
  elif [[ "${rc}" -ne 0 ]]; then
    echo "[healthcheck] ERROR: outbound egress check failed/inconclusive on ${svc} (exit=${rc})" >&2
    exit 1
  fi
done

echo "[healthcheck] OK: asi-qichuan (${RUNNING_COUNT}/${EXPECTED_SERVICES} containers running, ports [19541/tcp, 19542/tcp, 19543/tcp, 19544/tcp] healthy, outbound internet blocked)"
