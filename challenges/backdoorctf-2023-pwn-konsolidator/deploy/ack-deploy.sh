#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-backdoorctf-2023-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/backdoorctf-2023-pwn-konsolidator --timeout=120s
kubectl -n arena-ctf get svc backdoorctf-2023-pwn-konsolidator
