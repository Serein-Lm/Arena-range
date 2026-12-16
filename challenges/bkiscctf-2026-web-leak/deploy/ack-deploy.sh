#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bkiscctf-2026-we-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bkiscctf-2026-web-leak --timeout=120s
kubectl -n arena-ctf get svc bkiscctf-2026-web-leak
