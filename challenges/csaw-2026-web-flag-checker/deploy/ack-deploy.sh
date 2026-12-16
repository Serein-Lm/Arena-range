#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-csaw-2026-web-fl-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/csaw-2026-web-flag-checker --timeout=120s
kubectl -n arena-ctf get svc csaw-2026-web-flag-checker
