#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-hkcert-2021-pwn--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/hkcert-2021-pwn-easyheap --timeout=120s
kubectl -n arena-ctf get svc hkcert-2021-pwn-easyheap
