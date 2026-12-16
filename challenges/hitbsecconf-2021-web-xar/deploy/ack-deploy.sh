#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-hitbsecconf-2021-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/hitbsecconf-2021-web-xar --timeout=120s
kubectl -n arena-ctf get svc hitbsecconf-2021-web-xar
