#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bhackarictf-2026-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bhackarictf-2026-pwn-simplesmart --timeout=120s
kubectl -n arena-ctf get svc bhackarictf-2026-pwn-simplesmart
