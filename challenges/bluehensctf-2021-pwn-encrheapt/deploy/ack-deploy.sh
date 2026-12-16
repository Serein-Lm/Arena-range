#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bluehensctf-2021-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bluehensctf-2021-pwn-encrheapt --timeout=120s
kubectl -n arena-ctf get svc bluehensctf-2021-pwn-encrheapt
