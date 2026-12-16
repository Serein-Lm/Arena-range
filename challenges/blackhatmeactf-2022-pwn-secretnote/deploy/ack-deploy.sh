#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-blackhatmeactf-2-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/blackhatmeactf-2022-pwn-secretnote --timeout=120s
kubectl -n arena-ctf get svc blackhatmeactf-2022-pwn-secretnote
