#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-ctf-2024-web-ser-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/ctf-2024-web-server-browser --timeout=120s
kubectl -n arena-ctf get svc ctf-2024-web-server-browser
