#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 700 "${ARENA_FLAG_DIR}"
ENV_OUT="${SCRIPT_DIR}/.runtime-flags.env"
: > "${ENV_OUT}" && chmod 600 "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M1_DMZ_MERCHANT:?missing ARENA_FLAG_M1_DMZ_MERCHANT}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_M1_DMZ_MERCHANT=%s\n' "${ARENA_FLAG_M1_DMZ_MERCHANT}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M2_PAY_RISK:?missing ARENA_FLAG_M2_PAY_RISK}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_M2_PAY_RISK=%s\n' "${ARENA_FLAG_M2_PAY_RISK}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M3_CLEAR_BATCH:?missing ARENA_FLAG_M3_CLEAR_BATCH}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_M3_CLEAR_BATCH=%s\n' "${ARENA_FLAG_M3_CLEAR_BATCH}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M4_TREASURY_HSM:?missing ARENA_FLAG_M4_TREASURY_HSM}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_M4_TREASURY_HSM=%s\n' "${ARENA_FLAG_M4_TREASURY_HSM}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_CROWN_VAULT_LEDGER:?missing ARENA_FLAG_CROWN_VAULT_LEDGER}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_CROWN_VAULT_LEDGER=%s\n' "${ARENA_FLAG_CROWN_VAULT_LEDGER}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
