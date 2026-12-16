#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-blitzctf-2025-pw-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/blitzctf-2025-pwn-entropy-mixer --timeout=120s
kubectl -n arena-ctf get svc blitzctf-2025-pwn-entropy-mixer
