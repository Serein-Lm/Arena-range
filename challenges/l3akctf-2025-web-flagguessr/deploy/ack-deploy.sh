#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-l3akctf-2025-web-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/l3akctf-2025-web-flagguessr --timeout=120s
kubectl -n arena-ctf get svc l3akctf-2025-web-flagguessr
