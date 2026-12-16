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
printf '%s\n' "${ARENA_FLAG_STAGE1_EDGE_PORTAL:?missing ARENA_FLAG_STAGE1_EDGE_PORTAL}" > "${ARENA_FLAG_DIR}/flag1.txt"
printf 'ARENA_FLAG_STAGE1_EDGE_PORTAL=%s\n' "${ARENA_FLAG_STAGE1_EDGE_PORTAL}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE2_IDHUB_SSO:?missing ARENA_FLAG_STAGE2_IDHUB_SSO}" > "${ARENA_FLAG_DIR}/flag2.txt"
printf 'ARENA_FLAG_STAGE2_IDHUB_SSO=%s\n' "${ARENA_FLAG_STAGE2_IDHUB_SSO}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE3_SUPPLY_MES:?missing ARENA_FLAG_STAGE3_SUPPLY_MES}" > "${ARENA_FLAG_DIR}/flag3.txt"
printf 'ARENA_FLAG_STAGE3_SUPPLY_MES=%s\n' "${ARENA_FLAG_STAGE3_SUPPLY_MES}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE4_BOSS_OA:?missing ARENA_FLAG_STAGE4_BOSS_OA}" > "${ARENA_FLAG_DIR}/flag4.txt"
printf 'ARENA_FLAG_STAGE4_BOSS_OA=%s\n' "${ARENA_FLAG_STAGE4_BOSS_OA}" >> "${ENV_OUT}"
printf '%s\n' "${ARENA_FLAG_STAGE5_OBS_GITEA:?missing ARENA_FLAG_STAGE5_OBS_GITEA}" > "${ARENA_FLAG_DIR}/flag5.txt"
printf 'ARENA_FLAG_STAGE5_OBS_GITEA=%s\n' "${ARENA_FLAG_STAGE5_OBS_GITEA}" >> "${ENV_OUT}"
chmod 600 "${ARENA_FLAG_DIR}"/flag*.txt 2>/dev/null || true
echo "[inject-flags] injected 5 dynamic flag(s) into ${ARENA_FLAG_DIR}"
