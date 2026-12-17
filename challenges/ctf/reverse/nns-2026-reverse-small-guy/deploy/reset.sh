#!/usr/bin/env bash
# Unified clean-ECS reset script for nns-2026-reverse-small-guy:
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

echo "[reset] tearing down nns-2026-reverse-small-guy..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for nns-2026-reverse-small-guy..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting nns-2026-reverse-small-guy cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] nns-2026-reverse-small-guy reset complete and verified healthy"
