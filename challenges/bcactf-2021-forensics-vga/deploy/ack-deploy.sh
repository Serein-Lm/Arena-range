#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-bcactf-2021-fore-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/bcactf-2021-forensics-vga --timeout=120s
kubectl -n arena-ctf get svc bcactf-2021-forensics-vga
