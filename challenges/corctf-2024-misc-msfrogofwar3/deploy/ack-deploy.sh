#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-corctf-2024-misc-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/corctf-2024-misc-msfrogofwar3 --timeout=120s
kubectl -n arena-ctf get svc corctf-2024-misc-msfrogofwar3
