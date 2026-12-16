#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-ctfs-2022-misc-b-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/ctfs-2022-misc-buckeyectf-frog-universe --timeout=120s
kubectl -n arena-ctf get svc ctfs-2022-misc-buckeyectf-frog-universe
