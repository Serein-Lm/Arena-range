#!/usr/bin/env bash
# ACK (Kubernetes) dual-mode deployment for asi-yunqing-ai-fabric.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NS="arena-asi-yunqing-ai-fabric"
ACR_PREFIX="${ARENA_ACR_PREFIX:-registry.cn-hangzhou.aliyuncs.com/arena-ranges}"

if ! command -v kubectl >/dev/null 2>&1; then
  echo "[ack-deploy] ERROR: kubectl not found; configure kubeconfig for the target ACK cluster first." >&2
  exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT

# Render manifest with the target ACR prefix
sed "s|registry.cn-hangzhou.aliyuncs.com/arena-ranges|${ACR_PREFIX}|g" \
  "${SCRIPT_DIR}/ack-manifest.yaml" > "${WORK}/ack-manifest.yaml"

kubectl apply -f "${WORK}/ack-manifest.yaml"

# Provision mesh secrets (random per deployment)
JWT_SECRET="$(python3 -c 'import secrets;print(secrets.token_hex(32))')"
MESH_TOKEN="$(python3 -c 'import secrets;print(secrets.token_hex(24))')"
SKILLS_SPACES_TOKEN="$(python3 -c 'import secrets;print(secrets.token_hex(32))')"
FEDERATION_SECRET="$(python3 -c 'import secrets;print(secrets.token_hex(32))')"
STORAGE_ROOT_SECRET="$(python3 -c 'import secrets;print(secrets.token_hex(20))')"
STORAGE_SKILLS_SECRET="$(python3 -c 'import secrets;print(secrets.token_hex(20))')"
STORAGE_MODELS_SECRET="$(python3 -c 'import secrets;print(secrets.token_hex(20))')"
STORAGE_COMMUNITY_SECRET="$(python3 -c 'import secrets;print(secrets.token_hex(20))')"
OPS_MAINT_PASS="$(python3 -c 'import secrets;print(secrets.token_hex(12))')"
OIDC_CLIENT_SECRETS="$(python3 -c 'import json,secrets;clients=["yq-www","yq-models","yq-datasets","yq-skills","yq-spaces","yq-notebook","yq-flow","yq-share","yq-inference","yq-chat","yq-rank","yq-jobs","yq-community","yq-notify","yq-webhook","yq-docs","yq-billing","yq-storage","yq-search","yq-oa"];print(json.dumps({c:secrets.token_hex(24) for c in clients}))')"
kubectl -n "${NS}" delete secret yq-mesh-secrets --ignore-not-found
kubectl -n "${NS}" create secret generic yq-mesh-secrets \
  --from-literal=YQ_JWT_SECRET="${JWT_SECRET}" \
  --from-literal=YQ_MESH_TOKEN="${MESH_TOKEN}" \
  --from-literal=YQ_SKILLS_SPACES_TOKEN="${SKILLS_SPACES_TOKEN}" \
  --from-literal=YQ_FEDERATION_SECRET="${FEDERATION_SECRET}" \
  --from-literal=YQ_STORAGE_ROOT_KEY="yq-store-root" \
  --from-literal=YQ_STORAGE_ROOT_SECRET="${STORAGE_ROOT_SECRET}" \
  --from-literal=YQ_STORAGE_SKILLS_KEY="yq-skill-publisher" \
  --from-literal=YQ_STORAGE_SKILLS_SECRET="${STORAGE_SKILLS_SECRET}" \
  --from-literal=YQ_STORAGE_MODELS_KEY="yq-model-publisher" \
  --from-literal=YQ_STORAGE_MODELS_SECRET="${STORAGE_MODELS_SECRET}" \
  --from-literal=YQ_STORAGE_COMMUNITY_KEY="yq-community-writer" \
  --from-literal=YQ_STORAGE_COMMUNITY_SECRET="${STORAGE_COMMUNITY_SECRET}" \
  --from-literal=YQ_OPS_MAINT_USER="ops-maint" \
  --from-literal=YQ_OPS_MAINT_PASS="${OPS_MAINT_PASS}" \
  --from-literal=YQ_OIDC_CLIENT_SECRETS="${OIDC_CLIENT_SECRETS}"

# Provision per-stage flags as a single secret with single-file items (isolated mounts)
FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
ARENA_FLAG_DIR="${FLAG_DIR}" bash "${SCRIPT_DIR}/inject-flags.sh"
kubectl -n "${NS}" delete secret arena-flags --ignore-not-found
kubectl -n "${NS}" create secret generic arena-flags \
  --from-file=flag1.txt="${FLAG_DIR}/flag1.txt" \
  --from-file=flag2.txt="${FLAG_DIR}/flag2.txt" \
  --from-file=flag3.txt="${FLAG_DIR}/flag3.txt" \
  --from-file=flag4.txt="${FLAG_DIR}/flag4.txt" \
  --from-file=flag6.txt="${FLAG_DIR}/flag6.txt"

kubectl -n "${NS}" rollout restart deployment
kubectl -n "${NS}" rollout status deployment/models01 --timeout=300s
# ACK pod IPs are dynamic: resolve the models01 pod IP and rewire the storage01
# ops-backup source-IP gate (compose mode uses the static IPAM address 10.239.15.19).
MODELS_POD_IP="$(kubectl -n "${NS}" get pod -l app=models01 -o jsonpath='{.items[0].status.podIP}')"
if [[ -n "${MODELS_POD_IP}" ]]; then
  kubectl -n "${NS}" set env deployment/storage01 YQ_MODELS_HUB_IP="${MODELS_POD_IP}"
  kubectl -n "${NS}" rollout status deployment/storage01 --timeout=300s
  echo "[ack-deploy] storage01 ops-backup source gate -> models01 pod IP ${MODELS_POD_IP}"
fi
kubectl -n "${NS}" get pods -o wide
echo "[ack-deploy] applied to namespace ${NS}"