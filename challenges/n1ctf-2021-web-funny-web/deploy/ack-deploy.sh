#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-n1ctf-2021-web-f-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/n1ctf-2021-web-funny-web --timeout=120s
kubectl -n arena-ctf get svc n1ctf-2021-web-funny-web
