#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-sunshinectf-2025-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/sunshinectf-2025-reverse-access-code --timeout=120s
kubectl -n arena-ctf get svc sunshinectf-2025-reverse-access-code
