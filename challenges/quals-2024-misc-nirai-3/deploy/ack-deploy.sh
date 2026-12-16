#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-quals-2024-misc--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/quals-2024-misc-nirai-3 --timeout=120s
kubectl -n arena-ctf get svc quals-2024-misc-nirai-3
