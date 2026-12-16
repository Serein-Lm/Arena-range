#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 700 "${ARENA_FLAG_DIR}"
ENV_OUT="${SCRIPT_DIR}/.runtime-flags.env"
: > "${ENV_OUT}" && chmod 600 "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_MFA:?missing ARENA_FLAG_FLAG_MFA}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_FLAG_MFA=%s\n' "${ARENA_FLAG_FLAG_MFA}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_RAM:?missing ARENA_FLAG_FLAG_RAM}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_FLAG_RAM=%s\n' "${ARENA_FLAG_FLAG_RAM}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_MOUNT:?missing ARENA_FLAG_FLAG_MOUNT}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_FLAG_MOUNT=%s\n' "${ARENA_FLAG_FLAG_MOUNT}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_VNC:?missing ARENA_FLAG_FLAG_VNC}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_FLAG_VNC=%s\n' "${ARENA_FLAG_FLAG_VNC}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_FLAG_FLEET:?missing ARENA_FLAG_FLAG_FLEET}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_FLAG_FLEET=%s\n' "${ARENA_FLAG_FLAG_FLEET}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
