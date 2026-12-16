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
printf '%s\n' "${ARENA_FLAG_STAGE1_COMMUNITY_EDGE:?missing ARENA_FLAG_STAGE1_COMMUNITY_EDGE}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_STAGE1_COMMUNITY_EDGE=%s\n' "${ARENA_FLAG_STAGE1_COMMUNITY_EDGE}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE2_SHOP_ESCROW:?missing ARENA_FLAG_STAGE2_SHOP_ESCROW}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_STAGE2_SHOP_ESCROW=%s\n' "${ARENA_FLAG_STAGE2_SHOP_ESCROW}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE3_OFFICE_REVIEW:?missing ARENA_FLAG_STAGE3_OFFICE_REVIEW}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_STAGE3_OFFICE_REVIEW=%s\n' "${ARENA_FLAG_STAGE3_OFFICE_REVIEW}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE4_PRIVATE_TUNNEL:?missing ARENA_FLAG_STAGE4_PRIVATE_TUNNEL}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_STAGE4_PRIVATE_TUNNEL=%s\n' "${ARENA_FLAG_STAGE4_PRIVATE_TUNNEL}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE5_COMMERCIAL_PG:?missing ARENA_FLAG_STAGE5_COMMERCIAL_PG}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_STAGE5_COMMERCIAL_PG=%s\n' "${ARENA_FLAG_STAGE5_COMMERCIAL_PG}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
