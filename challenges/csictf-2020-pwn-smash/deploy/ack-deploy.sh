#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-csictf-2020-pwn--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/csictf-2020-pwn-smash --timeout=120s
kubectl -n arena-ctf get svc csictf-2020-pwn-smash
