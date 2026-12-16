#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-challenges-2025--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/challenges-2025-misc-omnibius --timeout=120s
kubectl -n arena-ctf get svc challenges-2025-misc-omnibius
