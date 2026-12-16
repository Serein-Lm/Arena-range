#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-c3ctf-2016-crypt-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/c3ctf-2016-crypto-ichnixwisse-250 --timeout=120s
kubectl -n arena-ctf get svc c3ctf-2016-crypto-ichnixwisse-250
