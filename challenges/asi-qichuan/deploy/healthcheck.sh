#!/usr/bin/env bash
# Unified fail-closed ECS healthcheck for asi-qichuan:
#   1) Verifies exact container count (25/25) is running,
#   2) Verifies all 0.0.0.0 exposed ports accept TCP connections,
#   3) Verifies outbound public internet egress is blocked on EVERY exposed entry container
#      (stdin-piped probe, zero nested quoting; fails closed on missing probe tool, exec error, or unexpected rc).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXPECTED_SERVICES=25

PS_OUT="$(docker compose --project-name "arena-asi-qichuan" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet)"
RUNNING_COUNT="$(printf '%s\n' "${PS_OUT}" | awk 'NF {c++} END {print c+0}')"
if [[ "${RUNNING_COUNT}" -ne "${EXPECTED_SERVICES}" ]]; then
  echo "[healthcheck] ERROR: expected ${EXPECTED_SERVICES} running container(s), found ${RUNNING_COUNT}" >&2
  exit 1
fi

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19541), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19541 (portal01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19542), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19542 (opendata01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19543), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19543 (eiapub01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19544), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19544 (jobpub01) unreachable" >&2; exit 1; }

for svc in "eiapub01" "jobpub01" "opendata01" "portal01"; do
  rc=0
  docker compose --project-name "arena-asi-qichuan" -f "${SCRIPT_DIR}/docker-compose.yml" \
    exec -T "${svc}" sh -s <<'EGRESS_PROBE' || rc=$?
set -u
if command -v python3 >/dev/null 2>&1; then
  python3 - <<'PY'
import errno, socket, sys
s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
s.settimeout(2)
try:
    rc = s.connect_ex(("1.1.1.1", 80))
except socket.timeout:
    sys.exit(0)
except OSError as exc:
    if exc.errno in (errno.ECONNREFUSED, errno.ENETUNREACH, errno.EHOSTUNREACH, errno.ETIMEDOUT, errno.EACCES, errno.EPERM):
        sys.exit(0)
    sys.exit(44)
finally:
    s.close()
if rc == 0:
    sys.exit(42)
if rc in (errno.ECONNREFUSED, errno.ENETUNREACH, errno.EHOSTUNREACH, errno.ETIMEDOUT, errno.EACCES, errno.EPERM, errno.EAGAIN, errno.EINPROGRESS):
    sys.exit(0)
sys.exit(44)
PY
  exit $?
elif command -v curl >/dev/null 2>&1; then
  crc=0
  curl -fsS --connect-timeout 2 --max-time 2 http://1.1.1.1 >/dev/null 2>&1 || crc=$?
  case "${crc}" in
    0) exit 42 ;;
    6|7|28) exit 0 ;;
    *) exit 44 ;;
  esac
elif command -v wget >/dev/null 2>&1; then
  wrc=0
  wget -T 2 -t 1 -qO- http://1.1.1.1 >/dev/null 2>&1 || wrc=$?
  case "${wrc}" in
    0) exit 42 ;;
    4) exit 0 ;;
    *) exit 44 ;;
  esac
else
  echo "missing egress probe binary (python3/curl/wget)" >&2
  exit 43
fi
EGRESS_PROBE
  if [[ "${rc}" -eq 42 ]]; then
    echo "[healthcheck] ERROR: outbound public internet egress MUST be blocked on ${svc}" >&2
    exit 1
  elif [[ "${rc}" -ne 0 ]]; then
    echo "[healthcheck] ERROR: outbound egress check failed/inconclusive on ${svc} (exit=${rc})" >&2
    exit 1
  fi
done

echo "[healthcheck] OK: asi-qichuan (${RUNNING_COUNT}/${EXPECTED_SERVICES} containers running, ports [19541/tcp, 19542/tcp, 19543/tcp, 19544/tcp] healthy, outbound internet blocked)"
