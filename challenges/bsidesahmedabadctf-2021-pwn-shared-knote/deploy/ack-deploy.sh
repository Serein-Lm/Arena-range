#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bsidesahmedabadc-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bsidesahmedabadctf-2021-pwn-shared-knote --timeout=120s
kubectl -n arena-ctf get svc bsidesahmedabadctf-2021-pwn-shared-knote
