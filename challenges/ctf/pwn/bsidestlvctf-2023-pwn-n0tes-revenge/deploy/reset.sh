#!/usr/bin/env bash
# Unified clean-ECS reset script for bsidestlvctf-2023-pwn-n0tes-revenge:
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

echo "[reset] tearing down bsidestlvctf-2023-pwn-n0tes-revenge..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for bsidestlvctf-2023-pwn-n0tes-revenge..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting bsidestlvctf-2023-pwn-n0tes-revenge cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] bsidestlvctf-2023-pwn-n0tes-revenge reset complete and verified healthy"
