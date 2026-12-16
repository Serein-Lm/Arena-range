#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RAW_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
if [[ "${RAW_FLAG_DIR}" != /* ]]; then
  RAW_FLAG_DIR="${SCRIPT_DIR}/${RAW_FLAG_DIR}"
fi
export ARENA_FLAG_DIR="$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "${RAW_FLAG_DIR}")"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 700 "${ARENA_FLAG_DIR}"
ENV_OUT="${SCRIPT_DIR}/.runtime-flags.env"
: > "${ENV_OUT}" && chmod 600 "${ENV_OUT}"
printf 'ARENA_FLAG_DIR=%s\n' "${ARENA_FLAG_DIR}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE1_PUB_PORTAL:?missing ARENA_FLAG_STAGE1_PUB_PORTAL}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_STAGE1_PUB_PORTAL=%s\n' "${ARENA_FLAG_STAGE1_PUB_PORTAL}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE2_EXCHANGE_HUB:?missing ARENA_FLAG_STAGE2_EXCHANGE_HUB}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_STAGE2_EXCHANGE_HUB=%s\n' "${ARENA_FLAG_STAGE2_EXCHANGE_HUB}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE3_INTAKE_CASE:?missing ARENA_FLAG_STAGE3_INTAKE_CASE}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_STAGE3_INTAKE_CASE=%s\n' "${ARENA_FLAG_STAGE3_INTAKE_CASE}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE4_ELECTRONIC_RECORDS:?missing ARENA_FLAG_STAGE4_ELECTRONIC_RECORDS}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_STAGE4_ELECTRONIC_RECORDS=%s\n' "${ARENA_FLAG_STAGE4_ELECTRONIC_RECORDS}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE5_CLOUD_CONTROL:?missing ARENA_FLAG_STAGE5_CLOUD_CONTROL}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_STAGE5_CLOUD_CONTROL=%s\n' "${ARENA_FLAG_STAGE5_CLOUD_CONTROL}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE6_MINISTRY_IAAS:?missing ARENA_FLAG_STAGE6_MINISTRY_IAAS}" > "${ARENA_FLAG_DIR}/flag6.txt"
printf 'ARENA_FLAG_STAGE6_MINISTRY_IAAS=%s\n' "${ARENA_FLAG_STAGE6_MINISTRY_IAAS}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 6 dynamic flag(s) into ${ARENA_FLAG_DIR}"
