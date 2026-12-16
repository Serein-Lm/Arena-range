#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bi0sctf-2025-for-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bi0sctf-2025-forensics-s4nct1m0ny --timeout=120s
kubectl -n arena-ctf get svc bi0sctf-2025-forensics-s4nct1m0ny
