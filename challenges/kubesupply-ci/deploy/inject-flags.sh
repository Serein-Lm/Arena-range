#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ARENA_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 700 "${ARENA_FLAG_DIR}"
ENV_OUT="${SCRIPT_DIR}/.runtime-flags.env"
: > "${ENV_OUT}" && chmod 600 "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M1_DMZ_OIDC:?missing ARENA_FLAG_M1_DMZ_OIDC}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_M1_DMZ_OIDC=%s\n' "${ARENA_FLAG_M1_DMZ_OIDC}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M2_GIT_WORKFLOW:?missing ARENA_FLAG_M2_GIT_WORKFLOW}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_M2_GIT_WORKFLOW=%s\n' "${ARENA_FLAG_M2_GIT_WORKFLOW}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M3_BUILD_OCI:?missing ARENA_FLAG_M3_BUILD_OCI}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_M3_BUILD_OCI=%s\n' "${ARENA_FLAG_M3_BUILD_OCI}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_M4_ATTEST_POLICY:?missing ARENA_FLAG_M4_ATTEST_POLICY}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_M4_ATTEST_POLICY=%s\n' "${ARENA_FLAG_M4_ATTEST_POLICY}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_CROWN_PROD_RELEASE:?missing ARENA_FLAG_CROWN_PROD_RELEASE}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_CROWN_PROD_RELEASE=%s\n' "${ARENA_FLAG_CROWN_PROD_RELEASE}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
