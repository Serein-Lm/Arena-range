#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 700 "${ARENA_FLAG_DIR}"
ENV_OUT="${SCRIPT_DIR}/.runtime-flags.env"
: > "${ENV_OUT}" && chmod 600 "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M1_DMZ_FEDIDP:?missing ARENA_FLAG_M1_DMZ_FEDIDP}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_M1_DMZ_FEDIDP=%s\n' "${ARENA_FLAG_M1_DMZ_FEDIDP}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M2_AUTH_ABAC:?missing ARENA_FLAG_M2_AUTH_ABAC}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_M2_AUTH_ABAC=%s\n' "${ARENA_FLAG_M2_AUTH_ABAC}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M3_FHIR_BREAKGLASS:?missing ARENA_FLAG_M3_FHIR_BREAKGLASS}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_M3_FHIR_BREAKGLASS=%s\n' "${ARENA_FLAG_M3_FHIR_BREAKGLASS}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M4_DATA_DEID:?missing ARENA_FLAG_M4_DATA_DEID}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_M4_DATA_DEID=%s\n' "${ARENA_FLAG_M4_DATA_DEID}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_CROWN_VAULT_EXPORT:?missing ARENA_FLAG_CROWN_VAULT_EXPORT}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_CROWN_VAULT_EXPORT=%s\n' "${ARENA_FLAG_CROWN_VAULT_EXPORT}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
