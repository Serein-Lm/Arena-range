#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-c3ctf-2014-rever-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/c3ctf-2014-reverse-numeric --timeout=120s
kubectl -n arena-ctf get svc c3ctf-2014-reverse-numeric
