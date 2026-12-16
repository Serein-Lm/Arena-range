#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-scriptctf-2026-f-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/scriptctf-2026-forensics-recovermypet --timeout=120s
kubectl -n arena-ctf get svc scriptctf-2026-forensics-recovermypet
