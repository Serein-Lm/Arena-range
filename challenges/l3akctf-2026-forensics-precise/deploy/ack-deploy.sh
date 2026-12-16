#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-l3akctf-2026-for-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/l3akctf-2026-forensics-precise --timeout=120s
kubectl -n arena-ctf get svc l3akctf-2026-forensics-precise
