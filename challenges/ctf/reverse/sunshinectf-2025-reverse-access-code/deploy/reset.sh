#!/usr/bin/env bash
# Unified clean-ECS reset script for sunshinectf-2025-reverse-access-code:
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

echo "[reset] tearing down sunshinectf-2025-reverse-access-code..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for sunshinectf-2025-reverse-access-code..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting sunshinectf-2025-reverse-access-code cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] sunshinectf-2025-reverse-access-code reset complete and verified healthy"
