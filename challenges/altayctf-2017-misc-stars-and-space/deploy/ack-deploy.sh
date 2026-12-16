#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-altayctf-2017-mi-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/altayctf-2017-misc-stars-and-space --timeout=120s
kubectl -n arena-ctf get svc altayctf-2017-misc-stars-and-space
