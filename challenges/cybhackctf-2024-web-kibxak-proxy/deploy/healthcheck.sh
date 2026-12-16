#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[ -f .env ] && source .env
PORT="${HOST_PORT:-20069}"
nc -z -w 3 127.0.0.1 "$PORT" && echo "HEALTHY 0.0.0.0:$PORT"
