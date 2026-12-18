#!/usr/bin/env bash
# Fail-closed healthcheck: every entry must answer HTTP and all 25 containers must run.
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-yunqing-ai-fabric}"
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

FAIL=0
for port in 19651 19652 19653 19654; do
  if ! curl -fsS -m 5 -A "Mozilla/5.0 (ArenaHealth/1.0)" "http://127.0.0.1:${port}/healthz" >/dev/null 2>&1; then
    echo "[healthcheck] FAIL: entry port ${port} /healthz unreachable" >&2
    FAIL=1
  fi
done

RUNNING=$(docker compose --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" ps --status running -q 2>/dev/null | wc -l)
if [[ "${RUNNING}" -ne 25 ]]; then
  echo "[healthcheck] FAIL: running containers ${RUNNING}/25" >&2
  FAIL=1
fi

# --- Outbound internet isolation (egress) verification: fail-closed ---
# Every non-public bridge of this project must be Internal:true.
for net in $(docker network ls --format '{{.Name}}' | grep "^${COMPOSE_PROJECT_NAME}_"); do
  internal=$(docker network inspect "$net" --format '{{.Internal}}' 2>/dev/null || echo "false")
  if [[ "$net" != *_yq-pub && "$internal" != "true" ]]; then
    echo "[healthcheck] FAIL: bridge ${net} is not internal:true (outbound isolation violated)" >&2
    FAIL=1
  fi
done
# Live egress probe: an internal-only data-zone container must NOT reach the public internet.
if docker compose --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" exec -T storage01 \
  python3 -c "import urllib.request;urllib.request.urlopen('http://1.1.1.1',timeout=3)" >/dev/null 2>&1; then
  echo "[healthcheck] FAIL: outbound internet reachable from internal zone (egress block violated)" >&2
  FAIL=1
fi

if [[ "${FAIL}" -ne 0 ]]; then
  exit 1
fi
echo "[healthcheck] OK: 4 entries healthy, 25/25 containers running"
exit 0
