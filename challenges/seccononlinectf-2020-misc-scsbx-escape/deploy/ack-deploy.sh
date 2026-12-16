#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-seccononlinectf--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/seccononlinectf-2020-misc-scsbx-escape --timeout=120s
kubectl -n arena-ctf get svc seccononlinectf-2020-misc-scsbx-escape
