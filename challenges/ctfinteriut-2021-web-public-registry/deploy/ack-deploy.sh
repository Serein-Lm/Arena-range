#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-ctfinteriut-2021-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/ctfinteriut-2021-web-public-registry --timeout=120s
kubectl -n arena-ctf get svc ctfinteriut-2021-web-public-registry
