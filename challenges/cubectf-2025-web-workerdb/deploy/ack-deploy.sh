#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-cubectf-2025-web-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/cubectf-2025-web-workerdb --timeout=120s
kubectl -n arena-ctf get svc cubectf-2025-web-workerdb
