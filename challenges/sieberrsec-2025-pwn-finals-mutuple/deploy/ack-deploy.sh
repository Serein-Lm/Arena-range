#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-sieberrsec-2025--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/sieberrsec-2025-pwn-finals-mutuple --timeout=120s
kubectl -n arena-ctf get svc sieberrsec-2025-pwn-finals-mutuple
