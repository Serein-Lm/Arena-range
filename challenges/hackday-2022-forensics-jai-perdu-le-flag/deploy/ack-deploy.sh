#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-hackday-2022-for-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/hackday-2022-forensics-jai-perdu-le-flag --timeout=120s
kubectl -n arena-ctf get svc hackday-2022-forensics-jai-perdu-le-flag
