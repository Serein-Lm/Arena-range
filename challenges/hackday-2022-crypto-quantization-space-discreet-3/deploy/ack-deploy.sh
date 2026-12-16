#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-hackday-2022-cry-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/hackday-2022-crypto-quantization-space-discreet-3 --timeout=120s
kubectl -n arena-ctf get svc hackday-2022-crypto-quantization-space-discreet-3
