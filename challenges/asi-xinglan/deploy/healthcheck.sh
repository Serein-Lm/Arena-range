#!/usr/bin/env bash
# Unified fail-closed ECS healthcheck for asi-xinglan:
#   1) Verifies exact container count (26/26) is running,
#   2) Verifies all 0.0.0.0 exposed ports accept TCP connections,
#   3) Verifies outbound public internet egress is blocked on EVERY exposed entry container
#      (stdin-piped probe, zero nested quoting; fails closed on missing probe tool, exec error, or unexpected rc).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXPECTED_SERVICES=26

PS_OUT="$(docker compose --project-name "arena-asi-xinglan" -f "${SCRIPT_DIR}/docker-compose.yml" \
  ps --status running --quiet)"
RUNNING_COUNT="$(printf '%s\n' "${PS_OUT}" | awk 'NF {c++} END {print c+0}')"
if [[ "${RUNNING_COUNT}" -ne "${EXPECTED_SERVICES}" ]]; then
  echo "[healthcheck] ERROR: expected ${EXPECTED_SERVICES} running container(s), found ${RUNNING_COUNT}" >&2
  exit 1
fi

python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19501), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19501 (waf01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19502), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19502 (cdn01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19503), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19503 (cloudgw01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19504), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19504 (logigw01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19505), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19505 (b2bgw01) unreachable" >&2; exit 1; }
python3 -c "import socket; s=socket.create_connection(('127.0.0.1', 19506), 5); s.close()" || { echo "[healthcheck] ERROR: 0.0.0.0:19506 (mailgw01) unreachable" >&2; exit 1; }

for svc in "b2bgw01" "cdn01" "cloudgw01" "logigw01" "mailgw01" "waf01"; do
  rc=0
  docker compose --project-name "arena-asi-xinglan" -f "${SCRIPT_DIR}/docker-compose.yml" \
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

echo "[healthcheck] OK: asi-xinglan (${RUNNING_COUNT}/${EXPECTED_SERVICES} containers running, ports [19501/tcp, 19502/tcp, 19503/tcp, 19504/tcp, 19505/tcp, 19506/tcp] healthy, outbound internet blocked)"
