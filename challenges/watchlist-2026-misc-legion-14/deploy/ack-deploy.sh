#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-watchlist-2026-m-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/watchlist-2026-misc-legion-14 --timeout=120s
kubectl -n arena-ctf get svc watchlist-2026-misc-legion-14
