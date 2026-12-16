#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 700 "${ARENA_FLAG_DIR}"
ENV_OUT="${SCRIPT_DIR}/.runtime-flags.env"
: > "${ENV_OUT}" && chmod 600 "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M1_DMZ_AUDIT:?missing ARENA_FLAG_M1_DMZ_AUDIT}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_M1_DMZ_AUDIT=%s\n' "${ARENA_FLAG_M1_DMZ_AUDIT}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M2_APP_DESER:?missing ARENA_FLAG_M2_APP_DESER}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_M2_APP_DESER=%s\n' "${ARENA_FLAG_M2_APP_DESER}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M3_BUILD_INTRANET:?missing ARENA_FLAG_M3_BUILD_INTRANET}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_M3_BUILD_INTRANET=%s\n' "${ARENA_FLAG_M3_BUILD_INTRANET}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M4_OPS_BINARY:?missing ARENA_FLAG_M4_OPS_BINARY}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_M4_OPS_BINARY=%s\n' "${ARENA_FLAG_M4_OPS_BINARY}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_CROWN_CLOUD_OTA:?missing ARENA_FLAG_CROWN_CLOUD_OTA}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_CROWN_CLOUD_OTA=%s\n' "${ARENA_FLAG_CROWN_CLOUD_OTA}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
