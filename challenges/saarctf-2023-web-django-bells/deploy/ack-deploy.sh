#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-saarctf-2023-web-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/saarctf-2023-web-django-bells --timeout=120s
kubectl -n arena-ctf get svc saarctf-2023-web-django-bells
