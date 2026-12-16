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
printf '%s\n' "${ARENA_FLAG_STAGE1_CLIENT_PORTAL:?missing ARENA_FLAG_STAGE1_CLIENT_PORTAL}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_STAGE1_CLIENT_PORTAL=%s\n' "${ARENA_FLAG_STAGE1_CLIENT_PORTAL}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE2_MARKET_MID:?missing ARENA_FLAG_STAGE2_MARKET_MID}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_STAGE2_MARKET_MID=%s\n' "${ARENA_FLAG_STAGE2_MARKET_MID}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE3_RISK_POLICY:?missing ARENA_FLAG_STAGE3_RISK_POLICY}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_STAGE3_RISK_POLICY=%s\n' "${ARENA_FLAG_STAGE3_RISK_POLICY}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE4_AUTHORITATIVE_LEDGER:?missing ARENA_FLAG_STAGE4_AUTHORITATIVE_LEDGER}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_STAGE4_AUTHORITATIVE_LEDGER=%s\n' "${ARENA_FLAG_STAGE4_AUTHORITATIVE_LEDGER}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE5_CUSTODY_VAULT:?missing ARENA_FLAG_STAGE5_CUSTODY_VAULT}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_STAGE5_CUSTODY_VAULT=%s\n' "${ARENA_FLAG_STAGE5_CUSTODY_VAULT}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
