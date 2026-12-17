#!/usr/bin/env bash
# Unified clean-ECS reset script for bsidesalgiers-2025-pwn-js:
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

echo "[reset] tearing down bsidesalgiers-2025-pwn-js..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for bsidesalgiers-2025-pwn-js..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting bsidesalgiers-2025-pwn-js cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] bsidesalgiers-2025-pwn-js reset complete and verified healthy"
