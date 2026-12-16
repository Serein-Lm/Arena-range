#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-balsn-2021-pwn-e-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/balsn-2021-pwn-elf-fortress --timeout=120s
kubectl -n arena-ctf get svc balsn-2021-pwn-elf-fortress
