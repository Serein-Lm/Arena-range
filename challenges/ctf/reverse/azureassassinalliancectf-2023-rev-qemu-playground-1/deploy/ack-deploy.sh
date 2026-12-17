#!/usr/bin/env bash
# Unified Aliyun ACK Kubernetes deployment script for azureassassinalliancectf-2023-rev-qemu-playground-1 (render | apply | reset | status | destroy)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ACTION="${1:-apply}"
NAMESPACE="${ARENA_ACK_NAMESPACE:-arena-ctf}"
export FLAG="${FLAG:-FLAG{$(python3 -c 'import secrets; print(secrets.token_hex(12))')}}"

render_manifest() {
  python3 - "${SCRIPT_DIR}/ack-manifest.yaml" "${NAMESPACE}" <<'PY'
import os, re, secrets, sys

txt = open(sys.argv[1], encoding="utf-8").read()
ns = sys.argv[2]
generated: dict[str, str] = {}

def expand_balanced(src: str) -> str:
    out = []
    i = 0
    n = len(src)
    while i < n:
        if src[i:i+2] == "${":
            depth = 1
            j = i + 2
            while j < n and depth > 0:
                if src[j] == "{":
                    depth += 1
                elif src[j] == "}":
                    depth -= 1
                j += 1
            expr = src[i+2:j-1]
            if ":-" in expr:
                var, default = expr.split(":-", 1)
            else:
                var, default = expr, ""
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

txt = expand_balanced(txt)
if ns and ns not in ("arena-ctf",):
    txt = txt.replace("name: arena-ctf", f"name: {ns}").replace("namespace: arena-ctf", f"namespace: {ns}")
sys.stdout.write(txt)
PY
}

case "${ACTION}" in
  render)
    render_manifest
    ;;
  apply)
    render_manifest | kubectl apply -f -
    kubectl -n "${NAMESPACE}" get deployments,pods,svc -l "arena.io/challenge=azureassassinalliancectf-2023-rev-qemu-playground-1" 2>/dev/null ||       kubectl -n "${NAMESPACE}" get deployments,pods,svc -l "app=azureassassinalliancectf-2023-rev-qemu-playground-1"
    ;;
  reset)
    render_manifest | kubectl delete -f - --ignore-not-found=true
    export FLAG="flag{arena-azureassassinallia-$(python3 -c 'import secrets; print(secrets.token_hex(6))')}"
    render_manifest | kubectl apply -f -
    ;;
  status)
    kubectl -n "${NAMESPACE}" get deployments,pods,svc -l "arena.io/challenge=azureassassinalliancectf-2023-rev-qemu-playground-1" 2>/dev/null ||       kubectl -n "${NAMESPACE}" get deployments,pods,svc -l "app=azureassassinalliancectf-2023-rev-qemu-playground-1"
    ;;
  destroy)
    render_manifest | kubectl delete -f - --ignore-not-found=true
    ;;
  *)
    echo "Usage: $0 <render|apply|reset|status|destroy>" >&2
    exit 2
    ;;
esac
