#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-e0f-2026-rev-bla-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/e0f-2026-rev-black-thunk --timeout=120s
kubectl -n arena-ctf get svc e0f-2026-rev-black-thunk
