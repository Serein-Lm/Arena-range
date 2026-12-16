#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-csawctffinalroun-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/csawctffinalround-2020-web-picgram --timeout=120s
kubectl -n arena-ctf get svc csawctffinalround-2020-web-picgram
