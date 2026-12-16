#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-buckeyectf-2023--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/buckeyectf-2023-web-infinity --timeout=120s
kubectl -n arena-ctf get svc buckeyectf-2023-web-infinity
