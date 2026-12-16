#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-z0d1ak-2026-pwn--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/z0d1ak-2026-pwn-expert-witness --timeout=120s
kubectl -n arena-ctf get svc z0d1ak-2026-pwn-expert-witness
