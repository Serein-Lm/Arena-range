#!/usr/bin/env bash
# Unified clean-ECS reset script for z0d1ak-2026-pwn-expert-witness:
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

echo "[reset] tearing down z0d1ak-2026-pwn-expert-witness..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for z0d1ak-2026-pwn-expert-witness..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting z0d1ak-2026-pwn-expert-witness cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] z0d1ak-2026-pwn-expert-witness reset complete and verified healthy"
