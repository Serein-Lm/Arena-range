#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-k17ctf-2026-web--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/k17ctf-2026-web-macrohard-azuer-6 --timeout=120s
kubectl -n arena-ctf get svc k17ctf-2026-web-macrohard-azuer-6
