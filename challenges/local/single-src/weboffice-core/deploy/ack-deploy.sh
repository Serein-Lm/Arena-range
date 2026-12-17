#!/usr/bin/env bash
# Unified Aliyun ACK Kubernetes deployment script for weboffice-core (Independent Namespace, Zero NetworkPolicy)
# Actions: render | apply | reset | status | destroy | auth
set +x
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

ACTION="apply"
if [[ $# -gt 0 && "$1" != --* ]]; then
  ACTION="$1"
  shift
fi

NAMESPACE="${ARENA_ACK_NAMESPACE:-arena-src-weboffice-core}"
KUBECONFIG_PATH="${KUBECONFIG:-}"
if [[ -z "${KUBECONFIG_PATH}" && -f "${HOME}/.kube/ack-beijing-arena.yaml" ]]; then
  KUBECONFIG_PATH="${HOME}/.kube/ack-beijing-arena.yaml"
fi
SERVICE_TYPE="${ARENA_ACK_SERVICE_TYPE:-ClusterIP}"
ACL_ID="${ARENA_ACK_ACL_ID:-}"
WHITELIST_CIDR="${ARENA_ACK_WHITELIST_CIDR:-}"
SLB_ID="${ARENA_ACK_SLB_ID:-}"
PULL_SECRET="${ARENA_ACK_PULL_SECRET:-acr-secret}"
ACR_ENV_FILE="${ARENA_ACR_ENV:-}"
ACR_REGION="${ARENA_ACR_REGION:-cn-beijing}"
ACR_INSTANCE_ID="${ARENA_ACR_INSTANCE_ID:-cri-afb9xltvar353i4c}"
ACR_REGISTRY="${ARENA_ACR_REGISTRY:-alictf-agent2027-registry.cn-beijing.cr.aliyuncs.com}"
ACR_ENDPOINT="${ARENA_ACR_ENDPOINT:-internet}"
WAIT_READY=0
DRY_RUN=0
SKIP_ACR_AUTH=0
REFRESH_ACR=0
DELETE_NS=0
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
    --acr-env) ACR_ENV_FILE="$2"; shift 2 ;;
    --acr-region) ACR_REGION="$2"; shift 2 ;;
    --acr-instance) ACR_INSTANCE_ID="$2"; shift 2 ;;
    --acr-registry) ACR_REGISTRY="$2"; shift 2 ;;
    --acr-endpoint) ACR_ENDPOINT="$2"; shift 2 ;;
    --wait) WAIT_READY=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --skip-acr-auth) SKIP_ACR_AUTH=1; shift ;;
    --refresh-acr) REFRESH_ACR=1; shift ;;
    --delete-namespace) DELETE_NS=1; shift ;;
    -h|--help)
      echo "Usage: $0 [render|apply|reset|status|destroy|auth] [--namespace arena-src-weboffice-core] [--kubeconfig FILE] [--flag FLAG] [--service-type ClusterIP|NodePort|LoadBalancer] [--whitelist IP/32 | --acl-id ACL] [--acr-env FILE] [--wait] [--dry-run] [--delete-namespace]"
      exit 0
      ;;
    *) echo "[ack-deploy] unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ -n "${ACR_ENV_FILE}" && -f "${ACR_ENV_FILE}" ]]; then
  while IFS= read -r ln || [[ -n "$ln" ]]; do
    ln="${ln%$'\r'}"
    [[ -z "$ln" || "$ln" == \#* || "$ln" != *=* ]] && continue
    k="${ln%%=*}"; v="${ln#*=}"
    [[ -z "${!k+x}" ]] && export "$k=$v"
  done < "${ACR_ENV_FILE}"
fi

if [[ -n "${FLAG_ARG}" ]]; then
  export FLAG="${FLAG_ARG}"
else
  export FLAG="${FLAG:-FLAG{arena-weboffice-core-$(python3 -c 'import secrets; print(secrets.token_hex(6))')}}"
fi

KUBECTL=(kubectl)
[[ -n "${KUBECONFIG_PATH}" ]] && KUBECTL+=(--kubeconfig "${KUBECONFIG_PATH}")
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
  if [[ -n "${ACR_USERNAME:-}" && -n "${ACR_PASSWORD:-}" ]]; then
    python3 - "${NAMESPACE}" "${PULL_SECRET}" "${ACR_REGISTRY}" <<'PY' | kctl apply -f - >/dev/null
import base64, json, os, sys
ns, name, reg = sys.argv[1], sys.argv[2], sys.argv[3]
user, pwd = os.environ["ACR_USERNAME"], os.environ["ACR_PASSWORD"]
auth = base64.b64encode(f"{user}:{pwd}".encode()).decode()
regs = [reg]
if "-registry." in reg and "-registry-vpc." not in reg:
    regs.append(reg.replace("-registry.", "-registry-vpc.", 1))
cfg = json.dumps({"auths": {r: {"username": user, "password": pwd, "auth": auth} for r in regs}}).encode()
print(json.dumps({
    "apiVersion": "v1", "kind": "Secret",
    "metadata": {"name": name, "namespace": ns},
    "type": "kubernetes.io/dockerconfigjson",
    "data": {".dockerconfigjson": base64.b64encode(cfg).decode()},
}))
PY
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
auth = base64.b64encode(f"{user}:{token}".encode()).decode()
regs = [reg]
if "-registry." in reg and "-registry-vpc." not in reg:
    regs.append(reg.replace("-registry.", "-registry-vpc.", 1))
cfg = json.dumps({"auths": {r: {"username": user, "password": token, "auth": auth} for r in regs}}).encode()
print(json.dumps({
    "apiVersion": "v1", "kind": "Secret",
    "metadata": {"name": name, "namespace": ns, "labels": {"arena.io/managed-by": "aliyun-vault"}},
    "type": "kubernetes.io/dockerconfigjson",
    "data": {".dockerconfigjson": base64.b64encode(cfg).decode()},
}))
PY
    return 0
  fi
  echo "[ack-deploy] ERROR: set ACR_USERNAME/ACR_PASSWORD or --acr-env, or install aliyun-vault" >&2
  exit 1
}

render_manifest() {
  local strip_ns="${1:-0}"
  python3 - "${SCRIPT_DIR}/ack-manifest.yaml" "${NAMESPACE}" "${SERVICE_TYPE}" "${ACL_ID}" "${SLB_ID}" "${PULL_SECRET}" "${strip_ns}" "${ACR_ENDPOINT}" <<'PY'
import os, secrets, sys, yaml

manifest_path, ns, svc_type, acl_id, slb_id, pull_secret, strip_ns, acr_ep = sys.argv[1:9]
txt = open(manifest_path, encoding="utf-8").read()
generated = {}

def expand(src):
    out, i, n = [], 0, len(src)
    while i < n:
        if src[i:i+2] == "${":
            depth, j = 1, i + 2
            while j < n and depth > 0:
                if src[j] == "{": depth += 1
                elif src[j] == "}": depth -= 1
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

docs = [d for d in yaml.safe_load_all(expand(txt)) if isinstance(d, dict)]
out_docs = []
for d in docs:
    kind = d.get("kind")
    if kind == "Namespace":
        if strip_ns == "1": continue
        d.setdefault("metadata", {})["name"] = ns
        out_docs.append(d)
        continue
    d.setdefault("metadata", {})["namespace"] = ns
    if kind == "Deployment":
        pspec = d.setdefault("spec", {}).setdefault("template", {}).setdefault("spec", {})
        if pull_secret:
            pspec["imagePullSecrets"] = [{"name": pull_secret}]
        if acr_ep == "vpc":
            for c in pspec.get("containers") or []:
                img = str(c.get("image") or "")
                if "-registry." in img and "-registry-vpc." not in img:
                    c["image"] = img.replace("-registry.", "-registry-vpc.", 1)
    elif kind == "Service":
        labels = d["metadata"].get("labels") or {}
        if str(labels.get("arena.io/exposed", "")).lower() == "true":
            d.setdefault("spec", {})["type"] = svc_type
            ann = dict(d["metadata"].get("annotations") or {})
            for k in list(ann.keys()):
                if k.startswith("service.beta.kubernetes.io/alibaba-cloud-loadbalancer-"):
                    ann.pop(k, None)
            if svc_type == "LoadBalancer":
                ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-spec"] = "slb.s1.small"
                ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-acl-status"] = "on"
                ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-acl-type"] = "white"
                if acl_id: ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-acl-id"] = acl_id
                if slb_id:
                    ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-id"] = slb_id
                    ann["service.beta.kubernetes.io/alibaba-cloud-loadbalancer-force-override-listeners"] = "false"
            if ann: d["metadata"]["annotations"] = ann
            else: d["metadata"].pop("annotations", None)
    out_docs.append(d)
sys.stdout.write(yaml.safe_dump_all(out_docs, sort_keys=False, allow_unicode=True))
PY
}

list_deployments() {
  render_manifest 1 | python3 -c 'import sys,yaml; [print(d["metadata"]["name"]) for d in yaml.safe_load_all(sys.stdin) if isinstance(d,dict) and d.get("kind")=="Deployment"]'
}

case "${ACTION}" in
  auth) ensure_acr_secret ;;
  render) render_manifest 0 ;;
  apply)
    if [[ "${DRY_RUN}" == "1" ]]; then
      render_manifest 1 | kctl apply --dry-run=server -f -
    else
      ensure_acr_secret
      render_manifest 0 | kctl apply -f -
      if [[ "${WAIT_READY}" == "1" ]]; then
        while IFS= read -r dep; do
          [[ -n "${dep}" ]] && kctl -n "${NAMESPACE}" rollout status "deployment/${dep}" --timeout=240s
        done < <(list_deployments)
      fi
      kctl -n "${NAMESPACE}" get deployments,pods,svc -o wide
    fi
    ;;
  reset)
    ensure_acr_secret
    render_manifest 1 | kctl delete -f - --ignore-not-found=true
    export FLAG="FLAG{arena-weboffice-core-$(python3 -c 'import secrets; print(secrets.token_hex(6))')}"
    render_manifest 0 | kctl apply -f -
    if [[ "${WAIT_READY}" == "1" ]]; then
      while IFS= read -r dep; do
        [[ -n "${dep}" ]] && kctl -n "${NAMESPACE}" rollout status "deployment/${dep}" --timeout=240s
      done < <(list_deployments)
    fi
    ;;
  status)
    kctl -n "${NAMESPACE}" get deployments,pods,svc -o wide
    ;;
  destroy)
    render_manifest 1 | kctl delete -f - --ignore-not-found=true
    if [[ "${DELETE_NS}" == "1" ]]; then
      kctl delete namespace "${NAMESPACE}" --ignore-not-found=true
    fi
    ;;
  *)
    echo "Usage: $0 <render|apply|reset|status|destroy|auth> [options]" >&2
    exit 2
    ;;
esac
