#!/usr/bin/env bash
# Unified clean-ECS reset script for tcp1p-2024-pwn-k-revenge:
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

echo "[reset] tearing down tcp1p-2024-pwn-k-revenge..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for tcp1p-2024-pwn-k-revenge..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting tcp1p-2024-pwn-k-revenge cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] tcp1p-2024-pwn-k-revenge reset complete and verified healthy"
