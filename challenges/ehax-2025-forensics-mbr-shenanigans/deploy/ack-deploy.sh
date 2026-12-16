#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-ehax-2025-forens-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/ehax-2025-forensics-mbr-shenanigans --timeout=120s
kubectl -n arena-ctf get svc ehax-2025-forensics-mbr-shenanigans
