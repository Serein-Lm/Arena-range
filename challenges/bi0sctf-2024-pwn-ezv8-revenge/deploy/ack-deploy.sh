#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bi0sctf-2024-pwn-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bi0sctf-2024-pwn-ezv8-revenge --timeout=120s
kubectl -n arena-ctf get svc bi0sctf-2024-pwn-ezv8-revenge
