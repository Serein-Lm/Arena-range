#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-pwnablekr-2026-p-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/pwnablekr-2026-pwn-ascii --timeout=120s
kubectl -n arena-ctf get svc pwnablekr-2026-pwn-ascii
