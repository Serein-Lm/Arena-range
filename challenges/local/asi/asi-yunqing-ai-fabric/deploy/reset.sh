#!/usr/bin/env bash
# Full reset: stop stack, rotate all dynamic flags, reseed business data, restart.
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-yunqing-ai-fabric}"
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

bash "${SCRIPT_DIR}/stop.sh"
ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}" bash "${SCRIPT_DIR}/inject-flags.sh" --rotate
exec bash "${SCRIPT_DIR}/start.sh"