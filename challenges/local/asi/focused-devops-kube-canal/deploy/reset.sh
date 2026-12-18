#!/usr/bin/env bash
# Unified clean-ECS reset for focused-devops-kube-canal:
# tear down, rotate dynamic flags, clean restart and health verification.
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-focused-devops-kube-canal}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SEED=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --seed) SEED="${2:-}"; shift 2 ;;
    *) shift ;;
  esac
done

echo "[reset] tearing down focused-devops-kube-canal..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for focused-devops-kube-canal..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting focused-devops-kube-canal cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] focused-devops-kube-canal reset complete and verified healthy"