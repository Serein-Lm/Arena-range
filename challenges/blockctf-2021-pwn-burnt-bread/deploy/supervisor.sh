#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
while true; do bash healthcheck.sh >/dev/null 2>&1 || bash start.sh; sleep 30; done
