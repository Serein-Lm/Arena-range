#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-haruulzangi-2026-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/haruulzangi-2026-misc-countersign --timeout=120s
kubectl -n arena-ctf get svc haruulzangi-2026-misc-countersign
