#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-wectf-2020-web-f-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/wectf-2020-web-faster-shop --timeout=120s
kubectl -n arena-ctf get svc wectf-2020-web-faster-shop
