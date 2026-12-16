#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bsidestlvctf-202-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bsidestlvctf-2023-pwn-n0tes-revenge --timeout=120s
kubectl -n arena-ctf get svc bsidestlvctf-2023-pwn-n0tes-revenge
