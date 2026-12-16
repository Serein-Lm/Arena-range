#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-b01lersctf-2023--$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/b01lersctf-2023-misc-minecraft-purdue --timeout=120s
kubectl -n arena-ctf get svc b01lersctf-2023-misc-minecraft-purdue
