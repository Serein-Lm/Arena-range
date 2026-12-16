#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-csaw-2023-forens-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/csaw-2023-forensics-forensings --timeout=120s
kubectl -n arena-ctf get svc csaw-2023-forensics-forensings
