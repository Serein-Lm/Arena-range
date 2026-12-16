#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bctf-2017-pwn-bo-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bctf-2017-pwn-boj --timeout=120s
kubectl -n arena-ctf get svc bctf-2017-pwn-boj
