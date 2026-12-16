#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-sunshinectf-2022-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/sunshinectf-2022-misc-peg-cheat --timeout=120s
kubectl -n arena-ctf get svc sunshinectf-2022-misc-peg-cheat
