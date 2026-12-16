#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bsidesalgiers-20-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bsidesalgiers-2025-pwn-js --timeout=120s
kubectl -n arena-ctf get svc bsidesalgiers-2025-pwn-js
