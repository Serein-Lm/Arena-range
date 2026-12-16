#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-tcp1p-2024-rever-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/tcp1p-2024-reverse-average-flag-checker --timeout=120s
kubectl -n arena-ctf get svc tcp1p-2024-reverse-average-flag-checker
