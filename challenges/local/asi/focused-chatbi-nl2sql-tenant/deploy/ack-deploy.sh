#!/usr/bin/env bash
# ACK (Kubernetes) deployment for focused-chatbi-nl2sql-tenant.
# Creates runtime secrets (dynamic flags + deployment secrets) then applies
# the dual-mode manifest. Requires kubectl configured for the target cluster.
#
# The manifest is written for namespace `arena-ranges` and the default ACR
# prefix. When either is overridden, cluster service names and image
# references are rewritten before applying. After every Deployment is Ready,
# a proxied business request is sent through the edge Service to prove the
# gateway resolves the API upstream via the cluster DNS.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CID="focused-chatbi-nl2sql-tenant"
NAMESPACE="${ARENA_ACK_NAMESPACE:-arena-ranges}"
ACR_PREFIX="${ARENA_ACR_PREFIX:-registry.cn-hangzhou.aliyuncs.com/arena-ranges}"
FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
ROLLOUT_TIMEOUT="${ARENA_ACK_ROLLOUT_TIMEOUT:-300s}"
SVC_SUFFIX="svc.cluster.local"

if [[ ! -f "${FLAG_DIR}/flag1.txt" || ! -f "${FLAG_DIR}/flag2.txt" ]]; then
  "${SCRIPT_DIR}/inject-flags.sh"
fi
if [[ ! -f "${SCRIPT_DIR}/.env" ]]; then
  echo "[ack-deploy] missing deploy/.env — run inject-flags.sh first" >&2
  exit 1
fi
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/.env"

command -v kubectl >/dev/null 2>&1 || { echo "[ack-deploy] kubectl not found" >&2; exit 1; }
kubectl version --request-timeout=20s >/dev/null 2>&1 || { echo "[ack-deploy] cannot reach the Kubernetes API server" >&2; exit 1; }

kubectl get namespace "${NAMESPACE}" >/dev/null 2>&1 || kubectl create namespace "${NAMESPACE}"

kubectl -n "${NAMESPACE}" create secret generic arena-flags \
  --from-file=flag1.txt="${FLAG_DIR}/flag1.txt" \
  --from-file=flag2.txt="${FLAG_DIR}/flag2.txt" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl -n "${NAMESPACE}" create secret generic arena-secrets \
  --from-literal=MYSQL_ROOT_PASSWORD="${MYSQL_ROOT_PASSWORD}" \
  --from-literal=BI_DB_APP_PASSWORD="${BI_DB_APP_PASSWORD}" \
  --from-literal=BI_DB_SHARED_PASSWORD="${BI_DB_SHARED_PASSWORD}" \
  --from-literal=BI_TOKEN_SECRET="${BI_TOKEN_SECRET}" \
  --from-literal=BI_STEWARD_PASSWORD="${BI_STEWARD_PASSWORD}" \
  --dry-run=client -o yaml | kubectl apply -f -

# Render the manifest for the target namespace / registry. sed literals are escaped.
esc_ns="$(printf '%s' "${NAMESPACE}" | sed -e 's/[&/\]/\\&/g')"
esc_acr="$(printf '%s' "${ACR_PREFIX%/}" | sed -e 's/[&/\]/\\&/g')"
MANIFEST="$(mktemp "${TMPDIR:-/tmp}/${CID}.ack.XXXXXX")"
trap 'rm -f "${MANIFEST}"' EXIT
sed -e "s/\.arena-ranges\.${SVC_SUFFIX}/.${esc_ns}.${SVC_SUFFIX}/g" \
    -e "s#registry\.cn-hangzhou\.aliyuncs\.com/arena-ranges/focused-chatbi-nl2sql-tenant/#${esc_acr}/${CID}/#g" \
    "${SCRIPT_DIR}/ack-manifest.yaml" > "${MANIFEST}"

kubectl -n "${NAMESPACE}" apply -f "${MANIFEST}"

# Every Deployment must reach Ready; a timeout on any of them fails the deploy.
for svc in mysql-tenants01 worker-catalog01 bi-app01 edge01; do
  kubectl -n "${NAMESPACE}" rollout status "deployment/${svc}" --timeout="${ROLLOUT_TIMEOUT}"
done

# Business request through the edge Service: nginx must resolve the API
# upstream through the cluster DNS and the backend must answer 401 for a
# token-less session call (502/503 = resolver or backend linkage failure).
EDGE_URL="http://edge01.${NAMESPACE}.${SVC_SUFFIX}:19641"
if ! kubectl -n "${NAMESPACE}" exec deployment/edge01 -- sh -c "
  wget -q -O /dev/null '${EDGE_URL}/' || { echo 'edge: portal page unreachable' >&2; exit 1; }
  wget -q -O /dev/null '${EDGE_URL}/healthz' || { echo 'edge: healthz unreachable' >&2; exit 1; }
  wget -q -O /dev/null '${EDGE_URL}/api/v1/auth/session' 2>&1 | grep -q '401' \
    || { echo 'edge: proxied business request did not return 401' >&2; exit 1; }
"; then
  echo "[ack-deploy] edge proxy business request failed in namespace ${NAMESPACE}" >&2
  exit 1
fi
echo "[ack-deploy] ${CID} applied to namespace ${NAMESPACE}; edge proxy request verified"
