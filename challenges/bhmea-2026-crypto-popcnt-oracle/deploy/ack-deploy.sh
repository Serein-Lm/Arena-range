#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bhmea-2026-crypt-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bhmea-2026-crypto-popcnt-oracle --timeout=120s
kubectl -n arena-ctf get svc bhmea-2026-crypto-popcnt-oracle
