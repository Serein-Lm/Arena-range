#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-nitectf-2025-web-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/nitectf-2025-web-single-sign-off --timeout=120s
kubectl -n arena-ctf get svc nitectf-2025-web-single-sign-off
