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
printf '%s\n' "${ARENA_FLAG_STAGE1_DMZ_PORTAL:?missing ARENA_FLAG_STAGE1_DMZ_PORTAL}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_STAGE1_DMZ_PORTAL=%s\n' "${ARENA_FLAG_STAGE1_DMZ_PORTAL}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE2_RETAIL_OMS:?missing ARENA_FLAG_STAGE2_RETAIL_OMS}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_STAGE2_RETAIL_OMS=%s\n' "${ARENA_FLAG_STAGE2_RETAIL_OMS}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE3_CLOUD_CTL:?missing ARENA_FLAG_STAGE3_CLOUD_CTL}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_STAGE3_CLOUD_CTL=%s\n' "${ARENA_FLAG_STAGE3_CLOUD_CTL}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE4_PAYMENT_EXT:?missing ARENA_FLAG_STAGE4_PAYMENT_EXT}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_STAGE4_PAYMENT_EXT=%s\n' "${ARENA_FLAG_STAGE4_PAYMENT_EXT}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE5_HQ_OFFICE:?missing ARENA_FLAG_STAGE5_HQ_OFFICE}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_STAGE5_HQ_OFFICE=%s\n' "${ARENA_FLAG_STAGE5_HQ_OFFICE}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE6_TRADE_DB:?missing ARENA_FLAG_STAGE6_TRADE_DB}" > "${ARENA_FLAG_DIR}/flag6.txt"
printf 'ARENA_FLAG_STAGE6_TRADE_DB=%s\n' "${ARENA_FLAG_STAGE6_TRADE_DB}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 6 dynamic flag(s) into ${ARENA_FLAG_DIR}"
