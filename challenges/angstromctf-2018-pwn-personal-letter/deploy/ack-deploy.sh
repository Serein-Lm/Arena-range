#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-angstromctf-2018-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/angstromctf-2018-pwn-personal-letter --timeout=120s
kubectl -n arena-ctf get svc angstromctf-2018-pwn-personal-letter
