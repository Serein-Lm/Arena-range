#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-vsl-2026-pwn-vku-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/vsl-2026-pwn-vku --timeout=120s
kubectl -n arena-ctf get svc vsl-2026-pwn-vku
