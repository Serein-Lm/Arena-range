#!/usr/bin/env bash
# Unified clean-ECS reset script for 07ctf-2026-web-nexusnft:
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

echo "[reset] tearing down 07ctf-2026-web-nexusnft..."
"${SCRIPT_DIR}/stop.sh"

echo "[reset] rotating dynamic flags for 07ctf-2026-web-nexusnft..."
if [[ -n "${SEED}" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh" --rotate --seed "${SEED}"
else
  "${SCRIPT_DIR}/inject-flags.sh" --rotate
fi

echo "[reset] starting 07ctf-2026-web-nexusnft cleanly..."
"${SCRIPT_DIR}/start.sh"
echo "[reset] 07ctf-2026-web-nexusnft reset complete and verified healthy"
