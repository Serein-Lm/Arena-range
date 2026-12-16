#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-blockctf-2021-pw-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/blockctf-2021-pwn-burnt-bread --timeout=120s
kubectl -n arena-ctf get svc blockctf-2021-pwn-burnt-bread
