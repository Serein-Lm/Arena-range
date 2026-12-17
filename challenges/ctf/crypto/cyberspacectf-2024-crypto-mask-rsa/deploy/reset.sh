#!/usr/bin/env bash
# Unified clean-ECS reset script for cyberspacectf-2024-crypto-mask-rsa:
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

echo "[reset] tearing down cyberspacectf-2024-crypto-mask-rsa..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for cyberspacectf-2024-crypto-mask-rsa..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting cyberspacectf-2024-crypto-mask-rsa cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] cyberspacectf-2024-crypto-mask-rsa reset complete and verified healthy"
