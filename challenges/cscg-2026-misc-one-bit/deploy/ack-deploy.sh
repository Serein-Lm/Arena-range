#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-cscg-2026-misc-o-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/cscg-2026-misc-one-bit --timeout=120s
kubectl -n arena-ctf get svc cscg-2026-misc-one-bit
