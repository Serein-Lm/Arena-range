#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export FLAG="${FLAG:-flag{arena-azureassassinall-$(date +%s)}}"
envsubst < ack-manifest.yaml | kubectl apply -f -
kubectl -n arena-ctf rollout status deployment/azureassassinalliancectf-2023-rev-qemu-playground-1 --timeout=120s
kubectl -n arena-ctf get svc azureassassinalliancectf-2023-rev-qemu-playground-1
