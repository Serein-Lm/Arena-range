#!/usr/bin/env bash
# Unified clean-ECS reset script for e0f-2026-rev-black-thunk:
#   1) Full teardown (containers, volumes, runtime flags),
#   2) Rotate fresh dynamic FLAG values,
#   3) Clean restart + fail-closed healthcheck verification.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SEED=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --seed) SEED="${2:-}"; shift 2 ;;
    *) shift ;;
  esac
done

echo "[reset] tearing down e0f-2026-rev-black-thunk..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for e0f-2026-rev-black-thunk..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting e0f-2026-rev-black-thunk cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] e0f-2026-rev-black-thunk reset complete and verified healthy"
