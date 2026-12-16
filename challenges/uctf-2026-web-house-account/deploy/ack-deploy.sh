#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-uctf-2026-web-ho-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/uctf-2026-web-house-account --timeout=120s
kubectl -n arena-ctf get svc uctf-2026-web-house-account
