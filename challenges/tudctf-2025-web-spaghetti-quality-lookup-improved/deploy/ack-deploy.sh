#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-tudctf-2025-web--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/tudctf-2025-web-spaghetti-quality-lookup-improved --timeout=120s
kubectl -n arena-ctf get svc tudctf-2025-web-spaghetti-quality-lookup-improved
