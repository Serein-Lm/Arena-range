#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-athackctf-2025-r-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/athackctf-2025-reverse-sandboxer --timeout=120s
kubectl -n arena-ctf get svc athackctf-2025-reverse-sandboxer
