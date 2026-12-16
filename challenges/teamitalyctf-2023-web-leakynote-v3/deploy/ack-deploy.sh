#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-teamitalyctf-202-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/teamitalyctf-2023-web-leakynote-v3 --timeout=120s
kubectl -n arena-ctf get svc teamitalyctf-2023-web-leakynote-v3
