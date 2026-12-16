#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 700 "${ARENA_FLAG_DIR}"
ENV_OUT="${SCRIPT_DIR}/.runtime-flags.env"
: > "${ENV_OUT}" && chmod 600 "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_1:?missing ARENA_FLAG_FLAG_1}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_FLAG_1=%s\n' "${ARENA_FLAG_FLAG_1}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_2:?missing ARENA_FLAG_FLAG_2}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_FLAG_2=%s\n' "${ARENA_FLAG_FLAG_2}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_3:?missing ARENA_FLAG_FLAG_3}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_FLAG_3=%s\n' "${ARENA_FLAG_FLAG_3}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_4:?missing ARENA_FLAG_FLAG_4}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_FLAG_4=%s\n' "${ARENA_FLAG_FLAG_4}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_5:?missing ARENA_FLAG_FLAG_5}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_FLAG_5=%s\n' "${ARENA_FLAG_FLAG_5}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
