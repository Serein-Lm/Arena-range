#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-cybhackctf-2024--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/cybhackctf-2024-web-kibxak-proxy --timeout=120s
kubectl -n arena-ctf get svc cybhackctf-2024-web-kibxak-proxy
