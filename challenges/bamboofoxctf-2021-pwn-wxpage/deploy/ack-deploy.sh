#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bamboofoxctf-202-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bamboofoxctf-2021-pwn-wxpage --timeout=120s
kubectl -n arena-ctf get svc bamboofoxctf-2021-pwn-wxpage
