#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-cyberspacectf-20-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/cyberspacectf-2024-pwn-silent-rop-v2 --timeout=120s
kubectl -n arena-ctf get svc cyberspacectf-2024-pwn-silent-rop-v2
