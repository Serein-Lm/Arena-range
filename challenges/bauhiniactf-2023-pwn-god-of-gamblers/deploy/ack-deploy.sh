#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bauhiniactf-2023-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bauhiniactf-2023-pwn-god-of-gamblers --timeout=120s
kubectl -n arena-ctf get svc bauhiniactf-2023-pwn-god-of-gamblers
