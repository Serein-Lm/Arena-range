#!/usr/bin/env bash
# Unified clean-ECS reset script for brunnerctf-2026-mobile-cakesearch:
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

echo "[reset] tearing down brunnerctf-2026-mobile-cakesearch..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for brunnerctf-2026-mobile-cakesearch..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting brunnerctf-2026-mobile-cakesearch cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] brunnerctf-2026-mobile-cakesearch reset complete and verified healthy"
