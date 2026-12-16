#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-alpacahack-2024--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/alpacahack-2024-pwn-ideabook --timeout=120s
kubectl -n arena-ctf get svc alpacahack-2024-pwn-ideabook
