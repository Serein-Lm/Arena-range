#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-starpwn-2026-mis-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/starpwn-2026-misc-glittercity-ost1-31 --timeout=120s
kubectl -n arena-ctf get svc starpwn-2026-misc-glittercity-ost1-31
