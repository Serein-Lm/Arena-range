#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-vuwctf-2026-pwn--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/vuwctf-2026-pwn-rewind --timeout=120s
kubectl -n arena-ctf get svc vuwctf-2026-pwn-rewind
