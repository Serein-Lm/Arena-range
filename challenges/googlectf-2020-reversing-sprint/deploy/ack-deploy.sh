#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-googlectf-2020-r-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/googlectf-2020-reversing-sprint --timeout=120s
kubectl -n arena-ctf get svc googlectf-2020-reversing-sprint
