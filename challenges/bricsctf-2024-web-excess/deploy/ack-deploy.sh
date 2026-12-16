#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bricsctf-2024-we-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bricsctf-2024-web-excess --timeout=120s
kubectl -n arena-ctf get svc bricsctf-2024-web-excess
