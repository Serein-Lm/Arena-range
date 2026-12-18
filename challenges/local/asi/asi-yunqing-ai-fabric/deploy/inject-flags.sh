#!/usr/bin/env bash
# Dynamic flag injection for asi-yunqing-ai-fabric (5 progressive vulnerability-boundary flags).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
mkdir -p "${FLAG_DIR}"

ROTATE=0
[[ "${1:-}" == "--rotate" ]] && ROTATE=1

gen_flag() {
  local stage="$1"
  python3 -c "import secrets; print('FLAG{yunqing_${stage}_' + secrets.token_hex(16) + '}')"
}

declare -A FLAGS=(
  [flag1.txt]="stage1_community"
  [flag2.txt]="stage2_identity"
  [flag3.txt]="stage3_runtime"
  [flag4.txt]="stage4_storage"
  [flag6.txt]="stage6_corp"
)

for fn in flag1.txt flag2.txt flag3.txt flag4.txt flag6.txt; do
  if [[ "${ROTATE}" == "1" || ! -s "${FLAG_DIR}/${fn}" ]]; then
    gen_flag "${FLAGS[$fn]}" > "${FLAG_DIR}/${fn}"
    chmod 0644 "${FLAG_DIR}/${fn}"
  fi
done

echo "[inject-flags] flags ready in ${FLAG_DIR}: $(ls -1 "${FLAG_DIR}" | tr '\n' ' ')"