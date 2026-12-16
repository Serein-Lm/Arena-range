#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-corctf-2025-misc-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/corctf-2025-misc-msfrogofwar4 --timeout=120s
kubectl -n arena-ctf get svc corctf-2025-misc-msfrogofwar4
