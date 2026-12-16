#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 700 "${ARENA_FLAG_DIR}"
ENV_OUT="${SCRIPT_DIR}/.runtime-flags.env"
: > "${ENV_OUT}" && chmod 600 "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG1:?missing ARENA_FLAG_FLAG1}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_FLAG1=%s\n' "${ARENA_FLAG_FLAG1}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG2:?missing ARENA_FLAG_FLAG2}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_FLAG2=%s\n' "${ARENA_FLAG_FLAG2}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG3:?missing ARENA_FLAG_FLAG3}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_FLAG3=%s\n' "${ARENA_FLAG_FLAG3}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG4:?missing ARENA_FLAG_FLAG4}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_FLAG4=%s\n' "${ARENA_FLAG_FLAG4}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG5:?missing ARENA_FLAG_FLAG5}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_FLAG5=%s\n' "${ARENA_FLAG_FLAG5}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
