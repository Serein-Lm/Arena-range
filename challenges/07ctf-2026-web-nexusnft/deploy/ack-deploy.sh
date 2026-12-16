#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-07ctf-2026-web-n-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/07ctf-2026-web-nexusnft --timeout=120s
kubectl -n arena-ctf get svc 07ctf-2026-web-nexusnft
