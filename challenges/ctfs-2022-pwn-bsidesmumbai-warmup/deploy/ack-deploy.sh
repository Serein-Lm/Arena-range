#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-ctfs-2022-pwn-bs-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/ctfs-2022-pwn-bsidesmumbai-warmup --timeout=120s
kubectl -n arena-ctf get svc ctfs-2022-pwn-bsidesmumbai-warmup
