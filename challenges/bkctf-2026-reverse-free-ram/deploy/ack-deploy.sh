#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bkctf-2026-rever-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bkctf-2026-reverse-free-ram --timeout=120s
kubectl -n arena-ctf get svc bkctf-2026-reverse-free-ram
