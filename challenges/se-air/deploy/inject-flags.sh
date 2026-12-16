#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 700 "${ARENA_FLAG_DIR}"
ENV_OUT="${SCRIPT_DIR}/.runtime-flags.env"
: > "${ENV_OUT}" && chmod 600 "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_SE_STAGE:?missing ARENA_FLAG_FLAG_SE_STAGE}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_FLAG_SE_STAGE=%s\n' "${ARENA_FLAG_FLAG_SE_STAGE}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_ADMIN_PANEL:?missing ARENA_FLAG_FLAG_ADMIN_PANEL}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_FLAG_ADMIN_PANEL=%s\n' "${ARENA_FLAG_FLAG_ADMIN_PANEL}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_SEAIR:?missing ARENA_FLAG_FLAG_SEAIR}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_FLAG_SEAIR=%s\n' "${ARENA_FLAG_FLAG_SEAIR}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 3 dynamic flag(s) into ${ARENA_FLAG_DIR}"
