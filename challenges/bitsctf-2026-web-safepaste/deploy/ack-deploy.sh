#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bitsctf-2026-web-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bitsctf-2026-web-safepaste --timeout=120s
kubectl -n arena-ctf get svc bitsctf-2026-web-safepaste
