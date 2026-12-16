#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-googlectf-2025-p-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/googlectf-2025-pwn-internship --timeout=120s
kubectl -n arena-ctf get svc googlectf-2025-pwn-internship
