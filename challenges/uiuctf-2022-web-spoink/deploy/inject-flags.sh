#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
FLAG_VAL="${1:-${FLAG:-flag{arena-dynamic}}}"
sed -i "s|^FLAG=.*|FLAG=${FLAG_VAL}|" .env 2>/dev/null || printf 'FLAG=%s\n' "$FLAG_VAL" > .env
echo "[inject-flags] updated .env FLAG"
