#!/usr/bin/env bash
# Clean-ECS reset: teardown -> rotate fresh dynamic flags -> clean restart.
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-focused-chatbi-nl2sql-tenant}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SEED=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --seed) SEED="${2:-}"; shift 2 ;;
    *) shift ;;
  esac
done

echo "[reset] tearing down focused-chatbi-nl2sql-tenant..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] focused-chatbi-nl2sql-tenant reset complete and verified healthy"