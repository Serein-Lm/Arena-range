#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-ctfinternacional-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/ctfinternacionalmetared-2024-web-open-googler --timeout=120s
kubectl -n arena-ctf get svc ctfinternacionalmetared-2024-web-open-googler
