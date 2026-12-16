#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-buckeyectf-2025--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/buckeyectf-2025-web-packages --timeout=120s
kubectl -n arena-ctf get svc buckeyectf-2025-web-packages
