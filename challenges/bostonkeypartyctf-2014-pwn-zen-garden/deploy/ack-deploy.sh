#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bostonkeypartyct-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bostonkeypartyctf-2014-pwn-zen-garden --timeout=120s
kubectl -n arena-ctf get svc bostonkeypartyctf-2014-pwn-zen-garden
