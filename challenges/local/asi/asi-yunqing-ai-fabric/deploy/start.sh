#!/usr/bin/env bash
# Unified clean-ECS startup for asi-yunqing-ai-fabric (arena-ecs-compose/1)
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-yunqing-ai-fabric}"
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

# Always provision FRESH random deployment secrets on every start (never baked into
# images or bundle; never reuse a stale or bundled .env — stop.sh removes it on teardown).
cp .env.example .env
{
  echo ""
  echo "YQ_JWT_SECRET=$(python3 -c 'import secrets;print(secrets.token_hex(32))')"
  echo "YQ_MESH_TOKEN=$(python3 -c 'import secrets;print(secrets.token_hex(24))')"
  echo "YQ_SKILLS_SPACES_TOKEN=$(python3 -c 'import secrets;print(secrets.token_hex(32))')"
  echo "YQ_FEDERATION_SECRET=$(python3 -c 'import secrets;print(secrets.token_hex(32))')"
  echo "YQ_STORAGE_ROOT_KEY=yq-store-root"
  echo "YQ_STORAGE_ROOT_SECRET=$(python3 -c 'import secrets;print(secrets.token_hex(20))')"
  echo "YQ_STORAGE_SKILLS_KEY=yq-skill-publisher"
  echo "YQ_STORAGE_SKILLS_SECRET=$(python3 -c 'import secrets;print(secrets.token_hex(20))')"
  echo "YQ_STORAGE_MODELS_KEY=yq-model-publisher"
  echo "YQ_STORAGE_MODELS_SECRET=$(python3 -c 'import secrets;print(secrets.token_hex(20))')"
  echo "YQ_STORAGE_COMMUNITY_KEY=yq-community-writer"
  echo "YQ_STORAGE_COMMUNITY_SECRET=$(python3 -c 'import secrets;print(secrets.token_hex(20))')"
  echo "YQ_OPS_MAINT_USER=ops-maint"
  echo "YQ_OPS_MAINT_PASS=$(python3 -c 'import secrets;print(secrets.token_hex(12))')"
  echo "YQ_OIDC_CLIENT_SECRETS=$(python3 -c 'import json,secrets;clients=["yq-www","yq-models","yq-datasets","yq-skills","yq-spaces","yq-notebook","yq-flow","yq-share","yq-inference","yq-chat","yq-rank","yq-jobs","yq-community","yq-notify","yq-webhook","yq-docs","yq-billing","yq-storage","yq-search","yq-oa"];print(json.dumps({c:secrets.token_hex(24) for c in clients}))')"
} >> .env

# Load caller-env-precedent defaults from .env (skip empty placeholders so the
# freshly appended real secret values are exported).
while IFS= read -r line || [[ -n "${line}" ]]; do
  line="${line%$'\r'}"
  [[ -z "${line}" || "${line}" == \#* || "${line}" != *=* ]] && continue
  k="${line%%=*}"
  v="${line#*=}"
  [[ -z "${v}" ]] && continue
  if [[ -z "${!k+x}" ]]; then
    export "${k}=${v}"
  fi
done < .env

bash "${SCRIPT_DIR}/inject-flags.sh"
docker compose --env-file "${SCRIPT_DIR}/.env" -f "${SCRIPT_DIR}/docker-compose.yml" up -d

if [[ "${ARENA_NO_SUPERVISOR:-0}" != "1" ]]; then
  if [[ -f "${SCRIPT_DIR}/.supervisor.pid" ]]; then
    kill "$(cat "${SCRIPT_DIR}/.supervisor.pid")" 2>/dev/null || true
    rm -f "${SCRIPT_DIR}/.supervisor.pid"
  fi
  nohup bash "${SCRIPT_DIR}/supervisor.sh" >/tmp/arena-supervisor-asi-yunqing-ai-fabric.log 2>&1 &
  echo $! > "${SCRIPT_DIR}/.supervisor.pid"
fi

WAIT_SEC="${ARENA_HEALTH_WAIT_SEC:-90}"
DEADLINE=$((SECONDS + WAIT_SEC))
while true; do
  if bash "${SCRIPT_DIR}/healthcheck.sh"; then
    echo "[start] asi-yunqing-ai-fabric is UP and verified healthy (project=${COMPOSE_PROJECT_NAME})"
    exit 0
  fi
  if (( SECONDS >= DEADLINE )); then
    echo "[start] ERROR: asi-yunqing-ai-fabric failed healthcheck after ${WAIT_SEC}s" >&2
    exit 1
  fi
  sleep 3
done