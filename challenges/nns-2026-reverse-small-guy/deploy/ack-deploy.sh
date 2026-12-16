#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-nns-2026-reverse-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/nns-2026-reverse-small-guy --timeout=120s
kubectl -n arena-ctf get svc nns-2026-reverse-small-guy
