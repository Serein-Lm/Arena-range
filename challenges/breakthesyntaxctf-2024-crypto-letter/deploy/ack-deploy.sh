#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-breakthesyntaxct-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/breakthesyntaxctf-2024-crypto-letter --timeout=120s
kubectl -n arena-ctf get svc breakthesyntaxctf-2024-crypto-letter
