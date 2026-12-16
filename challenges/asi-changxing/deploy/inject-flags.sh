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
printf '%s\n' "${ARENA_FLAG_STAGE1_MOBILITY_APP:?missing ARENA_FLAG_STAGE1_MOBILITY_APP}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_STAGE1_MOBILITY_APP=%s\n' "${ARENA_FLAG_STAGE1_MOBILITY_APP}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE2_DISPATCH_GEO:?missing ARENA_FLAG_STAGE2_DISPATCH_GEO}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_STAGE2_DISPATCH_GEO=%s\n' "${ARENA_FLAG_STAGE2_DISPATCH_GEO}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE3_TRIP_FACT_DB:?missing ARENA_FLAG_STAGE3_TRIP_FACT_DB}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_STAGE3_TRIP_FACT_DB=%s\n' "${ARENA_FLAG_STAGE3_TRIP_FACT_DB}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE4_CORP_BILLING:?missing ARENA_FLAG_STAGE4_CORP_BILLING}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_STAGE4_CORP_BILLING=%s\n' "${ARENA_FLAG_STAGE4_CORP_BILLING}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE5_SETTLEMENT_VAULT:?missing ARENA_FLAG_STAGE5_SETTLEMENT_VAULT}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_STAGE5_SETTLEMENT_VAULT=%s\n' "${ARENA_FLAG_STAGE5_SETTLEMENT_VAULT}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
