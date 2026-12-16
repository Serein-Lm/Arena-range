#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-ugractf-2024-mis-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/ugractf-2024-misc-awolfinunix --timeout=120s
kubectl -n arena-ctf get svc ugractf-2024-misc-awolfinunix
