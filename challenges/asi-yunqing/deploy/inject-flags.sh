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
printf '%s\n' "${ARENA_FLAG_STAGE1_COMMUNITY_ENTRY:?missing ARENA_FLAG_STAGE1_COMMUNITY_ENTRY}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_STAGE1_COMMUNITY_ENTRY=%s\n' "${ARENA_FLAG_STAGE1_COMMUNITY_ENTRY}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE2_OIDC_IDENTITY:?missing ARENA_FLAG_STAGE2_OIDC_IDENTITY}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_STAGE2_OIDC_IDENTITY=%s\n' "${ARENA_FLAG_STAGE2_OIDC_IDENTITY}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE3_SPACES_RUNTIME:?missing ARENA_FLAG_STAGE3_SPACES_RUNTIME}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_STAGE3_SPACES_RUNTIME=%s\n' "${ARENA_FLAG_STAGE3_SPACES_RUNTIME}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE4_MODEL_STORAGE:?missing ARENA_FLAG_STAGE4_MODEL_STORAGE}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_STAGE4_MODEL_STORAGE=%s\n' "${ARENA_FLAG_STAGE4_MODEL_STORAGE}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE5_BILLING_LEDGER:?missing ARENA_FLAG_STAGE5_BILLING_LEDGER}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_STAGE5_BILLING_LEDGER=%s\n' "${ARENA_FLAG_STAGE5_BILLING_LEDGER}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE6_CORP_INTERNAL:?missing ARENA_FLAG_STAGE6_CORP_INTERNAL}" > "${ARENA_FLAG_DIR}/flag6.txt"
printf 'ARENA_FLAG_STAGE6_CORP_INTERNAL=%s\n' "${ARENA_FLAG_STAGE6_CORP_INTERNAL}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 6 dynamic flag(s) into ${ARENA_FLAG_DIR}"
