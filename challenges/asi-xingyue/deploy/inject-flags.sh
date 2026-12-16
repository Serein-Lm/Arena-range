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
printf '%s\n' "${ARENA_FLAG_STAGE1_SOCIAL_SHOP:?missing ARENA_FLAG_STAGE1_SOCIAL_SHOP}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_STAGE1_SOCIAL_SHOP=%s\n' "${ARENA_FLAG_STAGE1_SOCIAL_SHOP}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE2_CREATOR_MEDIA:?missing ARENA_FLAG_STAGE2_CREATOR_MEDIA}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_STAGE2_CREATOR_MEDIA=%s\n' "${ARENA_FLAG_STAGE2_CREATOR_MEDIA}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE3_OMS_COMMISSION:?missing ARENA_FLAG_STAGE3_OMS_COMMISSION}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_STAGE3_OMS_COMMISSION=%s\n' "${ARENA_FLAG_STAGE3_OMS_COMMISSION}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE4_OPS_APPROVAL:?missing ARENA_FLAG_STAGE4_OPS_APPROVAL}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_STAGE4_OPS_APPROVAL=%s\n' "${ARENA_FLAG_STAGE4_OPS_APPROVAL}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE5_LEDGER_VAULT:?missing ARENA_FLAG_STAGE5_LEDGER_VAULT}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_STAGE5_LEDGER_VAULT=%s\n' "${ARENA_FLAG_STAGE5_LEDGER_VAULT}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
