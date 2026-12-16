#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-allesctf-2023-ga-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/allesctf-2023-game-license --timeout=120s
kubectl -n arena-ctf get svc allesctf-2023-game-license
