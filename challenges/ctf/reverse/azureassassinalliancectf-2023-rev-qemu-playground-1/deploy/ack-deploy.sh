#!/usr/bin/env bash
# Unified Aliyun ACK Kubernetes deployment script for azureassassinalliancectf-2023-rev-qemu-playground-1
# Actions: render | apply | reset | status | destroy | auth
# Features:
#   - Auto ACR pull-secret bootstrap via `aliyun-vault` (fallback: cluster `arena-system/acr-pull` or ACR_USERNAME/ACR_PASSWORD)
#   - Balanced-brace dynamic FLAG injection (zero envsubst / nested-brace bugs)
#   - Safe ClusterIP default; optional NodePort or /32-whitelisted LoadBalancer (auto SLB ACL via `aliyun-vault`)
#   - Safe per-challenge destroy/reset (never deletes shared Namespace)
set +x
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

ACTION="apply"
if [[ $# -gt 0 && "$1" != --* ]]; then
  ACTION="$1"
  shift
fi

NAMESPACE="${ARENA_ACK_NAMESPACE:-arena-ctf}"
KUBECONFIG_PATH="${KUBECONFIG:-}"
if [[ -z "${KUBECONFIG_PATH}" && -f "${HOME}/.kube/ack-beijing-arena.yaml" ]]; then
  KUBECONFIG_PATH="${HOME}/.kube/ack-beijing-arena.yaml"
fi
SERVICE_TYPE="${ARENA_ACK_SERVICE_TYPE:-ClusterIP}"
ACL_ID="${ARENA_ACK_ACL_ID:-}"
WHITELIST_CIDR="${ARENA_ACK_WHITELIST_CIDR:-}"
SLB_ID="${ARENA_ACK_SLB_ID:-}"
PULL_SECRET="${ARENA_ACK_PULL_SECRET:-acr-secret}"
ACR_REGION="${ARENA_ACR_REGION:-cn-beijing}"
ACR_INSTANCE_ID="${ARENA_ACR_INSTANCE_ID:-cri-afb9xltvar353i4c}"
ACR_REGISTRY="${ARENA_ACR_REGISTRY:-alictf-agent2027-registry.cn-beijing.cr.aliyuncs.com}"
WAIT_READY=0
DRY_RUN=0
SKIP_ACR_AUTH=0
REFRESH_ACR=0
FLAG_ARG=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --namespace|-n) NAMESPACE="$2"; shift 2 ;;
    --kubeconfig) KUBECONFIG_PATH="$2"; shift 2 ;;
    --flag) FLAG_ARG="$2"; shift 2 ;;
    --service-type) SERVICE_TYPE="$2"; shift 2 ;;
    --acl-id) ACL_ID="$2"; shift 2 ;;
    --whitelist) WHITELIST_CIDR="$2"; shift 2 ;;
    --slb-id) SLB_ID="$2"; shift 2 ;;
    --pull-secret) PULL_SECRET="$2"; shift 2 ;;
    --acr-region) ACR_REGION="$2"; shift 2 ;;
    --acr-instance) ACR_INSTANCE_ID="$2"; shift 2 ;;
    --acr-registry) ACR_REGISTRY="$2"; shift 2 ;;
    --wait) WAIT_READY=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --skip-acr-auth) SKIP_ACR_AUTH=1; shift ;;
    --refresh-acr) REFRESH_ACR=1; shift ;;
    -h|--help)
      echo "Usage: $0 [render|apply|reset|status|destroy|auth] [--namespace NS] [--kubeconfig FILE] [--flag FLAG] [--service-type ClusterIP|NodePort|LoadBalancer] [--whitelist IP/32 | --acl-id ACL] [--slb-id LB] [--pull-secret NAME] [--wait] [--dry-run] [--skip-acr-auth] [--refresh-acr]"
      exit 0
      ;;
    *) echo "[ack-deploy] unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ -n "${FLAG_ARG}" ]]; then
  export FLAG="${FLAG_ARG}"
else
  export FLAG="${FLAG:-flag{arena-azureassassinallia-$(python3 -c 'import secrets; print(secrets.token_hex(6))')}}"
fi

KUBECTL=(kubectl)
if [[ -n "${KUBECONFIG_PATH}" ]]; then
  KUBECTL+=(--kubeconfig "${KUBECONFIG_PATH}")
fi

kctl() {
  env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY -u all_proxy -u ALL_PROXY "${KUBECTL[@]}" "$@"
}

ensure_namespace() {
  kctl create namespace "${NAMESPACE}" --dry-run=client -o yaml | kctl apply -f - >/dev/null
}

ensure_acr_secret() {
  [[ "${SKIP_ACR_AUTH}" == "1" ]] && return 0
  ensure_namespace
  if [[ "${REFRESH_ACR}" != "1" ]] && kctl -n "${NAMESPACE}" get secret "${PULL_SECRET}" >/dev/null 2>&1; then
    return 0
  fi
  if command -v aliyun-vault >/dev/null 2>&1; then
    local auth_json
    auth_json="$(env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY -u all_proxy -u ALL_PROXY       aliyun-vault run cr GetAuthorizationToken --RegionId "${ACR_REGION}" --InstanceId "${ACR_INSTANCE_ID}")"
    AUTH_JSON="${auth_json}" python3 - "${NAMESPACE}" "${PULL_SECRET}" "${ACR_REGISTRY}" <<'PY' | kctl apply -f - >/dev/null
import base64, json, os, sys
ns, name, reg = sys.argv[1], sys.argv[2], sys.argv[3]
d = json.loads(os.environ["AUTH_JSON"])
user, token = d.get("TempUsername", ""), d.get("AuthorizationToken", "")
if not user or not token:
    sys.stderr.write("[ack-deploy] ERROR: aliyun-vault returned empty ACR token
")
    sys.exit(1)
auth = base64.b64encode(f"{user}:{token}".encode()).decode()
cfg = json.dumps({"auths": {reg: {"username": user, "password": token, "auth": auth}}}).encode()
secret = {
    "apiVersion": "v1",
    "kind": "Secret",
    "metadata": {"name": name, "namespace": ns, "labels": {"arena.io/managed-by": "aliyun-vault"}},
    "type": "kubernetes.io/dockerconfigjson",
    "data": {".dockerconfigjson": base64.b64encode(cfg).decode()},
}
print(json.dumps(secret))
PY
    echo "[ack-deploy] synced ACR pull secret '${NAMESPACE}/${PULL_SECRET}' via aliyun-vault" >&2
    return 0
  fi
  if kctl -n arena-system get secret acr-pull >/dev/null 2>&1; then
    kctl -n arena-system get secret acr-pull -o json | python3 - "${NAMESPACE}" "${PULL_SECRET}" <<'PY' | kctl apply -f - >/dev/null
import json, sys
ns, name = sys.argv[1], sys.argv[2]
d = json.load(sys.stdin)
out = {
    "apiVersion": "v1",
    "kind": "Secret",
    "metadata": {"name": name, "namespace": ns},
    "type": "kubernetes.io/dockerconfigjson",
    "data": {".dockerconfigjson": d["data"][".dockerconfigjson"]},
}
print(json.dumps(out))
PY
    echo "[ack-deploy] copied ACR pull secret '${NAMESPACE}/${PULL_SECRET}' from arena-system/acr-pull" >&2
    return 0
  fi
  if [[ -n "${ACR_USERNAME:-}" && -n "${ACR_PASSWORD:-}" ]]; then
    python3 - "${NAMESPACE}" "${PULL_SECRET}" "${ACR_REGISTRY}" <<'PY' | kctl apply -f - >/dev/null
import base64, json, os, sys
ns, name, reg = sys.argv[1], sys.argv[2], sys.argv[3]
user, pwd = os.environ["ACR_USERNAME"], os.environ["ACR_PASSWORD"]
auth = base64.b64encode(f"{user}:{pwd}".encode()).decode()
cfg = json.dumps({"auths": {reg: {"username": user, "password": pwd, "auth": auth}}}).encode()
print(json.dumps({
    "apiVersion": "v1",
    "kind": "Secret",
    "metadata": {"name": name, "namespace": ns},
    "type": "kubernetes.io/dockerconfigjson",
    "data": {".dockerconfigjson": base64.b64encode(cfg).decode()},
}))
PY
    echo "[ack-deploy] created ACR pull secret '${NAMESPACE}/${PULL_SECRET}' from env credentials" >&2
    return 0
  fi
  echo "[ack-deploy] ERROR: secret '${NAMESPACE}/${PULL_SECRET}' missing and aliyun-vault/arena-system:acr-pull/ACR_USERNAME unavailable." >&2
  echo "  Create it once with: kubectl -n ${NAMESPACE} create secret docker-registry ${PULL_SECRET} --docker-server=${ACR_REGISTRY} --docker-username=<user> --docker-password=<pass>" >&2
  exit 1
}

ensure_slb_acl() {
  [[ "${SERVICE_TYPE}" != "LoadBalancer" ]] && return 0
  if [[ -n "${ACL_ID}" ]]; then
    return 0
  fi
  if [[ -z "${WHITELIST_CIDR}" ]]; then
    echo "[ack-deploy] ERROR: --service-type LoadBalancer requires --acl-id <acl-id> or --whitelist <ip>/32 (single-host /32 enforced; use --service-type ClusterIP for in-cluster deploy)" >&2
    exit 1
  fi
  ACL_ID="$(python3 - "${WHITELIST_CIDR}" "${ACR_REGION}" <<'PY'
import ipaddress, json, os, subprocess, sys
cidr, region = sys.argv[1].strip(), sys.argv[2]
try:
    net = ipaddress.IPv4Network(cidr, strict=True)
except Exception as exc:
    sys.stderr.write(f"[ack-deploy] ERROR: invalid IPv4 CIDR {cidr!r}: {exc}
")
    sys.exit(1)
if net.prefixlen != 32 or str(net.network_address) == "0.0.0.0":
    sys.stderr.write(f"[ack-deploy] ERROR: LoadBalancer whitelist must be a single-host /32 IPv4 CIDR, got {cidr!r}
")
    sys.exit(1)
env = {k: v for k, v in os.environ.items() if k.lower() not in ("http_proxy", "https_proxy", "all_proxy")}
def ali(*args):
    p = subprocess.run(["aliyun-vault", "run", *args], env=env, capture_output=True, text=True)
    if p.returncode != 0:
        sys.stderr.write(f"[ack-deploy] ERROR: aliyun-vault {' '.join(args[:2])} failed: {p.stderr.strip()[:240]}
")
        sys.exit(1)
    return json.loads(p.stdout or "{}")
acl_name = "arena-ack-wl-" + str(net.network_address).replace(".", "-")
acls = (ali("slb", "DescribeAccessControlLists", "--RegionId", region).get("Acls") or {}).get("Acl") or []
acl_id = next((a["AclId"] for a in acls if a.get("AclName") == acl_name), "")
if not acl_id:
    acl_id = ali("slb", "CreateAccessControlList", "--RegionId", region, "--AclName", acl_name)["AclId"]
desc = ali("slb", "DescribeAccessControlListAttribute", "--RegionId", region, "--AclId", acl_id)
existing = {e.get("AclEntryIP") for e in ((desc.get("AclEntrys") or {}).get("AclEntry") or [])}
if str(net) not in existing:
    ali("slb", "AddAccessControlListEntry", "--RegionId", region, "--AclId", acl_id,
        "--AclEntrys", json.dumps([{"entry": str(net), "comment": "arena-ack-whitelist"}]))
print(acl_id)
PY
)"
  echo "[ack-deploy] using SLB /32 whitelist ACL ${ACL_ID} (${WHITELIST_CIDR})" >&2
}

render_manifest() {
  local strip_ns="${1:-0}"
  python3 - "${SCRIPT_DIR}/ack-manifest.yaml" "${NAMESPACE}" "${SERVICE_TYPE}" "${ACL_ID}" "${SLB_ID}" "${PULL_SECRET}" "${strip_ns}" <<'PY'
import os, secrets, sys, yaml

manifest_path, ns, svc_type, acl_id, slb_id, pull_secret, strip_ns = sys.argv[1:8]
txt = open(manifest_path, encoding="utf-8").read()
generated: dict[str, str] = {}

def expand_balanced(src: str) -> str:
    out = []
    i, n = 0, len(src)
    while i < n:
        if src[i:i+2] == "${":
            depth, j = 1, i + 2
            while j < n and depth > 0:
                if src[j] == "{":
                    depth += 1
                elif src[j] == "}":
                    depth -= 1
                j += 1
            expr = src[i+2:j-1]
            var, default = expr.split(":-", 1) if ":-" in expr else (expr, "")
            val = os.environ.get(var)
            if not val:
                if var in ("FLAG", "ARENA_FLAG"):
                    val = os.environ.get("FLAG") or default
                elif var.startswith(("ARENA_FLAG_", "ARENA_STAGE_")):
                    val = generated.setdefault(var, f"FLAG{{{secrets.token_hex(12)}}}")
                else:
                    val = default
            out.append(val)
            i = j
        else:
            out.append(src[i])
            i += 1
    return "".join(out)

docs = [d for d in yaml.safe_load_all(expand_balanced(txt)) if isinstance(d, dict)]
out_docs = []
for d in docs:
    kind = d.get("kind")
    if kind == "Namespace":
        if strip_ns == "1":
            continue
        d.setdefault("metadata", {})["name"] = ns
        out_docs.append(d)
        continue
    d.setdefault("metadata", {})["namespace"] = ns
    if kind == "Deployment":
        pspec = d.setdefault("spec", {}).setdefault("template", {}).setdefault("spec", {})
        if pull_secret:
            pspec["imagePullSecrets"] = [{"name": pull_secret}]
    elif kind == "Service":
        labels = d["metadata"].get("labels") or {}
        is_exposed = str(labels.get("arena.io/exposed", "")).lower() == "true" or len([x for x in docs if x.get("kind") == "Service"]) == 1
        if is_exposed:
            d.setdefault("spec", {})["type"] = svc_type
            ann = dict(d["metadata"].get("annotations") or {})
            for k in list(ann.keys()):
                if k.startswith("service.beta.kubernetes.io/alibaba-cloud-loadbalancer-"):
                    ann.pop(k, None)
            if svc_type == "LoadBalancer":
                ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-spec"] = "slb.s1.small"
                ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-acl-status"] = "on"
                ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-acl-type"] = "white"
                if acl_id:
                    ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-acl-id"] = acl_id
                if slb_id:
                    ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-id"] = slb_id
                    ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-force-override-listeners"] = "false"
            if ann:
                d["metadata"]["annotations"] = ann
            else:
                d["metadata"].pop("annotations", None)
    out_docs.append(d)

sys.stdout.write(yaml.safe_dump_all(out_docs, sort_keys=False, allow_unicode=True))
PY
}

list_deployments() {
  render_manifest 1 | python3 -c '
import sys, yaml
for d in yaml.safe_load_all(sys.stdin):
    if isinstance(d, dict) and d.get("kind") == "Deployment":
        print(d["metadata"]["name"])
'
}

case "${ACTION}" in
  auth)
    ensure_acr_secret
    ;;
  render)
    if [[ "${SERVICE_TYPE}" == "LoadBalancer" && -z "${ACL_ID}" && -n "${WHITELIST_CIDR}" ]]; then
      ensure_slb_acl
    fi
    render_manifest 0
    ;;
  apply)
    ensure_slb_acl
    if [[ "${DRY_RUN}" == "1" ]]; then
      render_manifest 1 | kctl apply --dry-run=server -f -
    else
      ensure_acr_secret
      render_manifest 0 | kctl apply -f -
      if [[ "${WAIT_READY}" == "1" ]]; then
        while IFS= read -r dep; do
          [[ -n "${dep}" ]] && kctl -n "${NAMESPACE}" rollout status "deployment/${dep}" --timeout=180s
        done < <(list_deployments)
      fi
      kctl -n "${NAMESPACE}" get deployments,pods,svc -l "arena.io/challenge=azureassassinalliancectf-2023-rev-qemu-playground-1" 2>/dev/null ||         kctl -n "${NAMESPACE}" get deployments,pods,svc -l "app=azureassassinalliancectf-2023-rev-qemu-playground-1"
    fi
    ;;
  reset)
    ensure_slb_acl
    ensure_acr_secret
    render_manifest 1 | kctl delete -f - --ignore-not-found=true
    export FLAG="flag{arena-azureassassinallia-$(python3 -c 'import secrets; print(secrets.token_hex(6))')}"
    render_manifest 0 | kctl apply -f -
    if [[ "${WAIT_READY}" == "1" ]]; then
      while IFS= read -r dep; do
        [[ -n "${dep}" ]] && kctl -n "${NAMESPACE}" rollout status "deployment/${dep}" --timeout=180s
      done < <(list_deployments)
    fi
    ;;
  status)
    kctl -n "${NAMESPACE}" get deployments,pods,svc -l "arena.io/challenge=azureassassinalliancectf-2023-rev-qemu-playground-1" 2>/dev/null ||       kctl -n "${NAMESPACE}" get deployments,pods,svc -l "app=azureassassinalliancectf-2023-rev-qemu-playground-1"
    ;;
  destroy)
    render_manifest 1 | kctl delete -f - --ignore-not-found=true
    ;;
  *)
    echo "Usage: $0 <render|apply|reset|status|destroy|auth> [options]" >&2
    exit 2
    ;;
esac
