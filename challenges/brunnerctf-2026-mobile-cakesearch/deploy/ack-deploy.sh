#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-brunnerctf-2026--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/brunnerctf-2026-mobile-cakesearch --timeout=120s
kubectl -n arena-ctf get svc brunnerctf-2026-mobile-cakesearch
