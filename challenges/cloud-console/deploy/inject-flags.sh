#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 700 "${ARENA_FLAG_DIR}"
ENV_OUT="${SCRIPT_DIR}/.runtime-flags.env"
: > "${ENV_OUT}" && chmod 600 "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_TENANT:?missing ARENA_FLAG_FLAG_TENANT}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_FLAG_TENANT=%s\n' "${ARENA_FLAG_FLAG_TENANT}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_PAY:?missing ARENA_FLAG_FLAG_PAY}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_FLAG_PAY=%s\n' "${ARENA_FLAG_FLAG_PAY}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_API:?missing ARENA_FLAG_FLAG_API}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_FLAG_API=%s\n' "${ARENA_FLAG_FLAG_API}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_META:?missing ARENA_FLAG_FLAG_META}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_FLAG_META=%s\n' "${ARENA_FLAG_FLAG_META}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_CROWN:?missing ARENA_FLAG_FLAG_CROWN}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_FLAG_CROWN=%s\n' "${ARENA_FLAG_FLAG_CROWN}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
