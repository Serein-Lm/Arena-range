#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bsidestlvctf-202-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bsidestlvctf-2022-web-tropical-api --timeout=120s
kubectl -n arena-ctf get svc bsidestlvctf-2022-web-tropical-api
