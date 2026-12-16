#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-ctfzone-2024-pwn-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/ctfzone-2024-pwn-loginator --timeout=120s
kubectl -n arena-ctf get svc ctfzone-2024-pwn-loginator
