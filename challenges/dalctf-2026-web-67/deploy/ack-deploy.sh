#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-dalctf-2026-web--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/dalctf-2026-web-67 --timeout=120s
kubectl -n arena-ctf get svc dalctf-2026-web-67
