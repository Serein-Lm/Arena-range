#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-cuschoolctf-2025-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/cuschoolctf-2025-misc-tik-tak-tik-tak --timeout=120s
kubectl -n arena-ctf get svc cuschoolctf-2025-misc-tik-tak-tik-tak
