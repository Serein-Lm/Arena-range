#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-uiuctf-2026-web--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/uiuctf-2026-web-explore-the-cave --timeout=120s
kubectl -n arena-ctf get svc uiuctf-2026-web-explore-the-cave
