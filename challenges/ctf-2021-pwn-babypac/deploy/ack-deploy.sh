#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-ctf-2021-pwn-bab-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/ctf-2021-pwn-babypac --timeout=120s
kubectl -n arena-ctf get svc ctf-2021-pwn-babypac
