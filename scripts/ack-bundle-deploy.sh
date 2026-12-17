#!/usr/bin/env bash
# Self-contained One-Click Aliyun ACK Bundle Deployer for Arena Delivery Packages & Arena-range.
# Zero platform dependency — works immediately after extracting any Arena delivery tarball.
#
# Quick Examples:
#   ./ack-bundle-deploy.sh list
#   ./ack-bundle-deploy.sh auth --namespace arena-ctf
#   ./ack-bundle-deploy.sh apply --challenge alpacahack-2024-pwn-ideabook --wait
#   ./ack-bundle-deploy.sh apply --challenge 07ctf-2026-web-nexusnft --service-type LoadBalancer --whitelist 47.111.13.205/32 --wait
#   ./ack-bundle-deploy.sh apply --all --namespace arena-ctf --service-type ClusterIP --parallel 12 --wait
#   ./ack-bundle-deploy.sh apply --category pwn,web --dry-run
#   ./ack-bundle-deploy.sh status --namespace arena-ctf
#   ./ack-bundle-deploy.sh destroy --all --namespace arena-ctf
set +x
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUNDLE_ROOT="${SCRIPT_DIR}"
if [[ -d "${SCRIPT_DIR}/../challenges" && ! -d "${SCRIPT_DIR}/challenges" ]]; then
  BUNDLE_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
fi

exec python3 - "${BUNDLE_ROOT}" "$@" <<'PY'
from __future__ import annotations

import argparse
import base64
import concurrent.futures
import hashlib
import ipaddress
import json
import os
import re
import secrets
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

import yaml

BUNDLE_ROOT = Path(sys.argv[1]).resolve()
ARGV = sys.argv[2:]

DEFAULT_KUBECONFIG = os.environ.get("KUBECONFIG") or (
    str(Path.home() / ".kube" / "ack-beijing-arena.yaml")
    if (Path.home() / ".kube" / "ack-beijing-arena.yaml").is_file()
    else ""
)
DEFAULT_ACR_REGION = os.environ.get("ARENA_ACR_REGION", "cn-beijing")
DEFAULT_ACR_INSTANCE = os.environ.get("ARENA_ACR_INSTANCE_ID", "cri-afb9xltvar353i4c")
DEFAULT_ACR_REGISTRY = os.environ.get(
    "ARENA_ACR_REGISTRY", "alictf-agent2027-registry.cn-beijing.cr.aliyuncs.com"
)
DEFAULT_PULL_SECRET = os.environ.get("ARENA_ACK_PULL_SECRET", "acr-secret")


def clean_env() -> dict[str, str]:
    return {
        k: v
        for k, v in os.environ.items()
        if k.lower() not in ("http_proxy", "https_proxy", "all_proxy")
    }


def load_acr_env_file(path_str: str) -> None:
    if not path_str:
        cand = BUNDLE_ROOT / "acr.env"
        if not cand.is_file():
            return
        p = cand
    else:
        p = Path(path_str)
        if not p.is_file():
            raise FileNotFoundError(f"ACR env file not found: {p}")
    for raw in p.read_text(encoding="utf-8", errors="ignore").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        if line.startswith("export "):
            line = line[7:].strip()
        k, v = line.split("=", 1)
        k, v = k.strip(), v.strip().strip("'\"")
        if k in ("ACR_USERNAME", "ACR_PASSWORD", "ARENA_ACR_REGISTRY", "ARENA_ACR_REGION", "ARENA_ACR_INSTANCE_ID"):
            os.environ.setdefault(k, v)


def discover_manifests() -> dict[str, dict[str, Any]]:
    """Discover all challenges with ACK manifests across flat, categorized, or ack-k8s bundle layouts."""
    found: dict[str, dict[str, Any]] = {}
    search_roots = [BUNDLE_ROOT / "challenges", BUNDLE_ROOT]
    for root in search_roots:
        if not root.is_dir():
            continue
        for mf in sorted(root.rglob("ack-manifest.yaml"), key=lambda p: p.as_posix()):
            if not mf.is_file():
                continue
            cdir = mf.parent.parent if mf.parent.name == "deploy" else mf.parent
            cid = cdir.name
            if cid in found:
                continue
            cat = ""
            suite = ""
            ch_yaml = cdir / "challenge.yaml"
            ch_json = cdir / "challenge.json"
            if ch_yaml.is_file():
                try:
                    spec = yaml.safe_load(ch_yaml.read_text(encoding="utf-8")) or {}
                    cat = str((spec.get("basic") or {}).get("category") or "").lower()
                except Exception:
                    pass
            elif ch_json.is_file():
                try:
                    spec = json.loads(ch_json.read_text(encoding="utf-8"))
                    cat = str(spec.get("category") or "").lower()
                    suite = str(spec.get("suite") or "")
                except Exception:
                    pass
            if not suite:
                try:
                    rel = cdir.relative_to(BUNDLE_ROOT / "challenges").parent.as_posix()
                    suite = "" if rel == "." else rel
                except ValueError:
                    suite = ""
            found[cid] = {
                "id": cid,
                "dir": cdir,
                "manifest": mf,
                "category": cat,
                "suite": suite,
            }
    return found


def kctl(kubeconfig: str, args: list[str], stdin_text: str | None = None, capture: bool = False) -> subprocess.CompletedProcess:
    cmd = ["kubectl"]
    if kubeconfig:
        cmd += ["--kubeconfig", kubeconfig]
    cmd += args
    return subprocess.run(cmd, input=stdin_text, text=True, capture_output=capture, env=clean_env())


def run_aliyun_vault(*args: str) -> dict[str, Any]:
    p = subprocess.run(["aliyun-vault", "run", *args], env=clean_env(), capture_output=True, text=True)
    if p.returncode != 0:
        raise RuntimeError(f"aliyun-vault {' '.join(args[:2])} failed: {(p.stderr or p.stdout).strip()[:240]}")
    return json.loads(p.stdout or "{}")


def ensure_namespace(kubeconfig: str, namespace: str) -> None:
    ns_doc = json.dumps({"apiVersion": "v1", "kind": "Namespace", "metadata": {"name": namespace}})
    p = kctl(kubeconfig, ["apply", "-f", "-"], stdin_text=ns_doc, capture=True)
    if p.returncode != 0:
        raise RuntimeError(f"failed to ensure namespace {namespace}: {p.stderr.strip()}")


def ensure_acr_pull_secret(
    kubeconfig: str,
    namespace: str,
    secret_name: str,
    region: str,
    acr_instance: str,
    registry: str,
    refresh: bool = False,
) -> str:
    ensure_namespace(kubeconfig, namespace)
    if not refresh:
        chk = kctl(kubeconfig, ["-n", namespace, "get", "secret", secret_name], capture=True)
        if chk.returncode == 0:
            return "existing"

    # Priority 1: Explicit temporary credentials via ACR_USERNAME/ACR_PASSWORD or acr.env (external recipients)
    user, pwd = os.environ.get("ACR_USERNAME", "").strip(), os.environ.get("ACR_PASSWORD", "").strip()
    if user and pwd:
        auth = base64.b64encode(f"{user}:{pwd}".encode()).decode()
        regs = [registry]
        if "-registry." in registry and "-registry-vpc." not in registry:
            regs.append(registry.replace("-registry.", "-registry-vpc.", 1))
        cfg = json.dumps({"auths": {r: {"username": user, "password": pwd, "auth": auth} for r in regs}}).encode()
        sec = {
            "apiVersion": "v1",
            "kind": "Secret",
            "metadata": {"name": secret_name, "namespace": namespace},
            "type": "kubernetes.io/dockerconfigjson",
            "data": {".dockerconfigjson": base64.b64encode(cfg).decode()},
        }
        p = kctl(kubeconfig, ["apply", "-f", "-"], stdin_text=json.dumps(sec), capture=True)
        if p.returncode != 0:
            raise RuntimeError(f"create ACR secret from env failed: {p.stderr.strip()}")
        return "acr-env"

    # Priority 2: aliyun-vault (internal operator host)
    if shutil.which("aliyun-vault"):
        tok = run_aliyun_vault("cr", "GetAuthorizationToken", "--RegionId", region, "--InstanceId", acr_instance)
        user, pwd = str(tok.get("TempUsername") or ""), str(tok.get("AuthorizationToken") or "")
        if not user or not pwd:
            raise RuntimeError("aliyun-vault returned empty ACR credentials")
        auth = base64.b64encode(f"{user}:{pwd}".encode()).decode()
        regs = [registry]
        if "-registry." in registry and "-registry-vpc." not in registry:
            regs.append(registry.replace("-registry.", "-registry-vpc.", 1))
        cfg = json.dumps({"auths": {r: {"username": user, "password": pwd, "auth": auth} for r in regs}}).encode()
        sec = {
            "apiVersion": "v1",
            "kind": "Secret",
            "metadata": {
                "name": secret_name,
                "namespace": namespace,
                "labels": {"arena.io/managed-by": "aliyun-vault"},
            },
            "type": "kubernetes.io/dockerconfigjson",
            "data": {".dockerconfigjson": base64.b64encode(cfg).decode()},
        }
        p = kctl(kubeconfig, ["apply", "-f", "-"], stdin_text=json.dumps(sec), capture=True)
        if p.returncode != 0:
            raise RuntimeError(f"apply ACR secret failed: {p.stderr.strip()}")
        return "aliyun-vault"

    # Priority 3: existing arena-system/acr-pull (if present in cluster)
    cp = kctl(kubeconfig, ["-n", "arena-system", "get", "secret", "acr-pull", "-o", "json"], capture=True)
    if cp.returncode == 0:
        src = json.loads(cp.stdout)
        sec = {
            "apiVersion": "v1",
            "kind": "Secret",
            "metadata": {"name": secret_name, "namespace": namespace},
            "type": "kubernetes.io/dockerconfigjson",
            "data": {".dockerconfigjson": src["data"][".dockerconfigjson"]},
        }
        p = kctl(kubeconfig, ["apply", "-f", "-"], stdin_text=json.dumps(sec), capture=True)
        if p.returncode != 0:
            raise RuntimeError(f"copy arena-system/acr-pull failed: {p.stderr.strip()}")
        return "copied-from-arena-system"

    raise RuntimeError(
        f"ACR pull secret '{namespace}/{secret_name}' missing. Pass --acr-env ./acr.env or set ACR_USERNAME and ACR_PASSWORD."
    )


def ensure_slb_acl(service_type: str, acl_id: str, whitelist_cidr: str, region: str) -> str:
    if service_type != "LoadBalancer":
        return ""
    if acl_id:
        return acl_id
    if not whitelist_cidr:
        raise ValueError(
            "--service-type LoadBalancer requires --acl-id <id> or --whitelist <ip>/32 "
            "(single-host /32 whitelist enforced; use --service-type ClusterIP for in-cluster deploy)"
        )
    net = ipaddress.IPv4Network(whitelist_cidr.strip(), strict=True)
    if net.prefixlen != 32 or str(net.network_address) == "0.0.0.0":
        raise ValueError(f"LoadBalancer whitelist must be single-host /32 IPv4 CIDR, got {whitelist_cidr!r}")
    acl_name = "arena-ack-wl-" + str(net.network_address).replace(".", "-")
    acls = (run_aliyun_vault("slb", "DescribeAccessControlLists", "--RegionId", region).get("Acls") or {}).get("Acl") or []
    found_id = next((a["AclId"] for a in acls if a.get("AclName") == acl_name), "")
    if not found_id:
        found_id = run_aliyun_vault("slb", "CreateAccessControlList", "--RegionId", region, "--AclName", acl_name)["AclId"]
    desc = run_aliyun_vault("slb", "DescribeAccessControlListAttribute", "--RegionId", region, "--AclId", found_id)
    existing = {e.get("AclEntryIP") for e in ((desc.get("AclEntrys") or {}).get("AclEntry") or [])}
    if str(net) not in existing:
        run_aliyun_vault(
            "slb",
            "AddAccessControlListEntry",
            "--RegionId",
            region,
            "--AclId",
            found_id,
            "--AclEntrys",
            json.dumps([{"entry": str(net), "comment": "arena-ack-whitelist"}]),
        )
    return found_id


def expand_balanced_vars(src: str, flag_val: str, cid: str = "", seed: str = "") -> str:
    out: list[str] = []
    generated: dict[str, str] = {}
    i, n = 0, len(src)
    while i < n:
        if src[i : i + 2] == "${":
            depth, j = 1, i + 2
            while j < n and depth > 0:
                if src[j] == "{":
                    depth += 1
                elif src[j] == "}":
                    depth -= 1
                j += 1
            expr = src[i + 2 : j - 1]
            var, default = expr.split(":-", 1) if ":-" in expr else (expr, "")
            if var in ("FLAG", "ARENA_FLAG"):
                val = flag_val or os.environ.get(var) or default
            elif os.environ.get(var):
                val = os.environ[var]
            elif var.startswith(("ARENA_FLAG_", "ARENA_STAGE_")):
                if var not in generated:
                    if seed:
                        tok = hashlib.sha256(f"{seed}:{cid}:{var}".encode()).hexdigest()[:24]
                    else:
                        tok = secrets.token_hex(12)
                    generated[var] = f"FLAG{{{tok}}}"
                val = generated[var]
            else:
                val = default
            out.append(val)
            i = j
        else:
            out.append(src[i])
            i += 1
    return "".join(out)


def manifest_default_namespace(manifest_path: Path) -> str:
    try:
        for d in yaml.safe_load_all(manifest_path.read_text(encoding="utf-8")):
            if not isinstance(d, dict):
                continue
            if d.get("kind") == "Namespace":
                name = str((d.get("metadata") or {}).get("name") or "").strip()
                if name:
                    return name
            ns = str((d.get("metadata") or {}).get("namespace") or "").strip()
            if ns:
                return ns
    except Exception:
        pass
    return "arena-ctf"


def resolve_target_namespace(manifest_path: Path, cid: str, ns_arg: str, ns_prefix: str = "") -> str:
    if ns_prefix:
        raw = f"{ns_prefix.rstrip('-')}-{cid}"
        return re.sub(r"[^a-z0-9-]+", "-", raw.lower()).strip("-")[:63].rstrip("-")
    if not ns_arg or ns_arg == "auto":
        return manifest_default_namespace(manifest_path)
    return ns_arg


def k8s_service_name(raw: str) -> str:
    s = re.sub(r"[^a-z0-9-]+", "-", raw.lower()).strip("-")
    if not s or not s[0].isalpha():
        s = "ctf-" + s
    return s[:63].rstrip("-")


def render_challenge_docs(
    manifest_path: Path,
    flag_val: str,
    namespace: str,
    service_type: str,
    acl_id: str,
    slb_id: str,
    pull_secret: str,
    include_namespace: bool,
    acr_endpoint: str = "internet",
    cid: str = "",
    seed: str = "",
) -> list[dict[str, Any]]:
    txt = expand_balanced_vars(manifest_path.read_text(encoding="utf-8"), flag_val, cid=cid, seed=seed)
    docs = [d for d in yaml.safe_load_all(txt) if isinstance(d, dict)]
    svc_count = sum(1 for d in docs if d.get("kind") == "Service")
    out_docs: list[dict[str, Any]] = []
    for d in docs:
        kind = d.get("kind")
        if kind == "Namespace":
            if not include_namespace:
                continue
            d.setdefault("metadata", {})["name"] = namespace
            out_docs.append(d)
            continue
        d.setdefault("metadata", {})["namespace"] = namespace
        if kind == "Deployment":
            pspec = d.setdefault("spec", {}).setdefault("template", {}).setdefault("spec", {})
            if pull_secret:
                pspec["imagePullSecrets"] = [{"name": pull_secret}]
            if acr_endpoint == "vpc":
                for c in pspec.get("containers") or []:
                    img = str(c.get("image") or "")
                    if "-registry." in img and "-registry-vpc." not in img:
                        c["image"] = img.replace("-registry.", "-registry-vpc.", 1)
        elif kind == "Service":
            sname = str(d["metadata"].get("name") or "")
            if sname and not re.match(r"^[a-z]([-a-z0-9]{0,61}[a-z0-9])?$", sname):
                d["metadata"]["name"] = k8s_service_name(sname)
            labels = d["metadata"].get("labels") or {}
            is_exposed = str(labels.get("arena.io/exposed", "")).lower() == "true" or svc_count == 1
            if is_exposed:
                d.setdefault("spec", {})["type"] = service_type
                ann = dict(d["metadata"].get("annotations") or {})
                for k in list(ann.keys()):
                    if k.startswith("service.beta.kubernetes.io/alibaba-cloud-loadbalancer-"):
                        ann.pop(k, None)
                if service_type == "LoadBalancer":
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
    return out_docs


def make_flag(cid: str, explicit: str, seed: str) -> str:
    if explicit:
        return explicit
    if seed:
        tok = hashlib.sha256(f"{seed}:{cid}".encode()).hexdigest()[:16]
        return f"flag{{arena-{cid[:16]}-{tok}}}"
    return f"flag{{arena-{cid[:16]}-{secrets.token_hex(6)}}}"


def select_targets(catalog: dict[str, dict[str, Any]], args: argparse.Namespace) -> list[str]:
    if getattr(args, "all", False):
        return sorted(catalog.keys())
    selected: list[str] = []
    if getattr(args, "challenge", ""):
        for tok in args.challenge.split(","):
            t = tok.strip()
            if not t:
                continue
            if t not in catalog:
                raise SystemExit(f"[ack-bundle] unknown challenge: {t}")
            selected.append(t)
    if getattr(args, "category", ""):
        cats = {c.strip().lower() for c in args.category.split(",") if c.strip()}
        for cid, info in sorted(catalog.items()):
            if info["category"] in cats:
                selected.append(cid)
    if getattr(args, "suite", ""):
        want = args.suite.strip().strip("/")
        for cid, info in sorted(catalog.items()):
            if info["suite"] == want or info["suite"].startswith(want + "/"):
                selected.append(cid)
    return list(dict.fromkeys(selected))


def main() -> int:
    catalog = discover_manifests()
    ap = argparse.ArgumentParser(
        prog="ack-bundle-deploy.sh",
        description="Self-contained One-Click Aliyun ACK Bundle Deployer (aliyun-vault integrated)",
    )
    sub = ap.add_subparsers(dest="cmd", required=True)

    sp_list = sub.add_parser("list", help="List all challenges inside this delivery bundle")
    sp_list.add_argument("--category", default="")
    sp_list.add_argument("--suite", default="")

    sp_auth = sub.add_parser("auth", help="Bootstrap/refresh ACR pull secret (acr.env / ACR_USERNAME / aliyun-vault)")
    sp_auth.add_argument("--namespace", "-n", default="arena-ctf")
    sp_auth.add_argument("--kubeconfig", default=DEFAULT_KUBECONFIG)
    sp_auth.add_argument("--pull-secret", default=DEFAULT_PULL_SECRET)
    sp_auth.add_argument("--acr-env", default="", help="Optional path to acr.env (auto-loads ./acr.env if present)")
    sp_auth.add_argument("--acr-region", default=DEFAULT_ACR_REGION)
    sp_auth.add_argument("--acr-instance", default=DEFAULT_ACR_INSTANCE)
    sp_auth.add_argument("--acr-registry", default=DEFAULT_ACR_REGISTRY)
    sp_auth.add_argument("--refresh", action="store_true")

    def add_target_and_ack_flags(sp: argparse.ArgumentParser, with_exec: bool = True) -> None:
        sp.add_argument("--challenge", default="", help="Single or comma-separated challenge ID(s)")
        sp.add_argument("--category", default="", help="Comma-separated CTF categories (pwn,web,misc,crypto,reverse,forensics,blockchain,mobile)")
        sp.add_argument("--suite", default="", help="Suite path filter (e.g. ctf/pwn, alictf/v3-c19ea551)")
        sp.add_argument("--all", action="store_true", help="Select all challenges in this delivery package")
        sp.add_argument("--namespace", "-n", default="auto", help="Target K8s namespace (default 'auto' preserves each manifest's independent namespace)")
        sp.add_argument("--namespace-prefix", default="", help="Optional prefix for independent per-challenge namespaces (<prefix>-<challenge_id>)")
        sp.add_argument("--service-type", default="ClusterIP", choices=["ClusterIP", "NodePort", "LoadBalancer"])
        sp.add_argument("--acl-id", default="")
        sp.add_argument("--whitelist", default="", help="Single-host /32 IPv4 CIDR for LoadBalancer SLB ACL via aliyun-vault")
        sp.add_argument("--slb-id", default="", help="Optional existing Aliyun SLB ID to share across Services")
        sp.add_argument("--pull-secret", default=DEFAULT_PULL_SECRET)
        sp.add_argument("--flag", default="", help="Explicit FLAG value (single challenge)")
        sp.add_argument("--flag-seed", default="", help="Deterministic seed for generating per-challenge dynamic flags")
        sp.add_argument("--acr-env", default="", help="Optional path to acr.env (auto-loads ./acr.env if present)")
        sp.add_argument("--acr-region", default=DEFAULT_ACR_REGION)
        sp.add_argument("--acr-instance", default=DEFAULT_ACR_INSTANCE)
        sp.add_argument("--acr-registry", default=DEFAULT_ACR_REGISTRY)
        sp.add_argument("--acr-endpoint", default="internet", choices=["internet", "vpc"], help="Use ACR internet or VPC-internal domain")
        if with_exec:
            sp.add_argument("--kubeconfig", default=DEFAULT_KUBECONFIG)
            sp.add_argument("--parallel", type=int, default=8)
            sp.add_argument("--wait", action="store_true")
            sp.add_argument("--dry-run", action="store_true", help="Server-side validation (`kubectl apply --dry-run=server`)")
            sp.add_argument("--skip-acr-auth", action="store_true")
            sp.add_argument("--refresh-acr", action="store_true")

    add_target_and_ack_flags(sub.add_parser("render", help="Render ACK YAML to stdout"), with_exec=False)
    add_target_and_ack_flags(sub.add_parser("apply", help="One-click deploy selected challenge(s) to ACK"), with_exec=True)

    sp_st = sub.add_parser("status", help="Show deployed ACK workloads in namespace(s)")
    sp_st.add_argument("--namespace", "-n", default="auto")
    sp_st.add_argument("--namespace-prefix", default="")
    sp_st.add_argument("--challenge", default="")
    sp_st.add_argument("--kubeconfig", default=DEFAULT_KUBECONFIG)

    sp_del = sub.add_parser("destroy", help="Delete selected challenge(s) from ACK (preserves Namespace unless --delete-namespace)")
    sp_del.add_argument("--challenge", default="")
    sp_del.add_argument("--category", default="")
    sp_del.add_argument("--suite", default="")
    sp_del.add_argument("--all", action="store_true")
    sp_del.add_argument("--namespace", "-n", default="auto")
    sp_del.add_argument("--namespace-prefix", default="")
    sp_del.add_argument("--kubeconfig", default=DEFAULT_KUBECONFIG)
    sp_del.add_argument("--parallel", type=int, default=8)
    sp_del.add_argument("--delete-namespace", action="store_true")

    args = ap.parse_args(ARGV)

    if args.cmd == "list":
        cids = select_targets(catalog, argparse.Namespace(all=(not args.category and not args.suite), challenge="", category=args.category, suite=args.suite))
        print(f"Bundle ACK challenges ({len(cids)} / {len(catalog)} total):")
        for cid in cids:
            it = catalog[cid]
            print(f"  - {cid:48s}  cat={it['category'] or '-':10s}  suite={it['suite'] or '-'}")
        return 0

    if args.cmd == "auth":
        load_acr_env_file(args.acr_env)
        src = ensure_acr_pull_secret(
            args.kubeconfig, args.namespace, args.pull_secret, args.acr_region, args.acr_instance, args.acr_registry, refresh=args.refresh
        )
        print(json.dumps({"ok": True, "namespace": args.namespace, "secret": args.pull_secret, "source": src}))
        return 0

    if args.cmd == "status":
        if args.namespace and args.namespace != "auto" and not args.namespace_prefix:
            kargs = ["-n", args.namespace, "get", "deployments,pods,svc", "-o", "wide"]
            if args.challenge:
                kargs += ["-l", f"arena.io/challenge={args.challenge}"]
            return kctl(args.kubeconfig, kargs).returncode
        target_cids = select_targets(catalog, argparse.Namespace(all=(not args.challenge), challenge=args.challenge, category="", suite=""))
        namespaces = list(dict.fromkeys(
            resolve_target_namespace(catalog[cid]["manifest"], cid, args.namespace, args.namespace_prefix) for cid in target_cids
        ))
        rc = 0
        for ns in namespaces:
            print(f"=== namespace: {ns} ===")
            p = kctl(args.kubeconfig, ["-n", ns, "get", "deployments,pods,svc", "-o", "wide"])
            if p.returncode != 0:
                rc = p.returncode
        return rc

    if args.cmd == "render":
        cids = select_targets(catalog, args)
        if not cids:
            raise SystemExit("[ack-bundle] specify --challenge, --category, --suite, or --all")
        acl_id = ensure_slb_acl(args.service_type, args.acl_id, args.whitelist, args.acr_region) if (args.service_type == "LoadBalancer" and (args.acl_id or args.whitelist)) else args.acl_id
        all_docs = []
        seen_ns: set[str] = set()
        for cid in cids:
            ns = resolve_target_namespace(catalog[cid]["manifest"], cid, args.namespace, args.namespace_prefix)
            inc_ns = ns not in seen_ns
            seen_ns.add(ns)
            flag = make_flag(cid, args.flag if len(cids) == 1 else "", args.flag_seed)
            all_docs.extend(
                render_challenge_docs(
                    catalog[cid]["manifest"],
                    flag,
                    ns,
                    args.service_type,
                    acl_id,
                    args.slb_id,
                    args.pull_secret,
                    include_namespace=inc_ns,
                    acr_endpoint=args.acr_endpoint,
                    cid=cid,
                    seed=args.flag_seed,
                )
            )
        sys.stdout.write(yaml.safe_dump_all(all_docs, sort_keys=False, allow_unicode=True))
        return 0

    if args.cmd == "apply":
        load_acr_env_file(args.acr_env)
        cids = select_targets(catalog, args)
        if not cids:
            raise SystemExit("[ack-bundle] specify --challenge, --category, --suite, or --all")
        acl_id = ensure_slb_acl(args.service_type, args.acl_id, args.whitelist, args.acr_region)
        ns_by_cid = {
            cid: resolve_target_namespace(catalog[cid]["manifest"], cid, args.namespace, args.namespace_prefix)
            for cid in cids
        }
        unique_ns = list(dict.fromkeys(ns_by_cid.values()))
        auth_src = "skipped"
        if not args.dry_run and not args.skip_acr_auth:
            for ns in unique_ns:
                auth_src = ensure_acr_pull_secret(
                    args.kubeconfig, ns, args.pull_secret, args.acr_region, args.acr_instance, args.acr_registry, refresh=args.refresh_acr
                )
        elif not args.dry_run:
            for ns in unique_ns:
                ensure_namespace(args.kubeconfig, ns)

        def apply_one(cid: str) -> tuple[str, str, bool, str, str]:
            ns = ns_by_cid[cid]
            flag = make_flag(cid, args.flag if len(cids) == 1 else "", args.flag_seed)
            try:
                docs = render_challenge_docs(
                    catalog[cid]["manifest"],
                    flag,
                    ns,
                    args.service_type,
                    acl_id,
                    args.slb_id,
                    args.pull_secret,
                    include_namespace=False,
                    acr_endpoint=args.acr_endpoint,
                    cid=cid,
                    seed=args.flag_seed,
                )
                yml = yaml.safe_dump_all(docs, sort_keys=False, allow_unicode=True)
                kargs = ["apply", "--dry-run=server", "-f", "-"] if args.dry_run else ["apply", "-f", "-"]
                p = kctl(args.kubeconfig, kargs, stdin_text=yml, capture=True)
                if p.returncode != 0:
                    return cid, ns, False, (p.stderr or p.stdout).strip()[:300], ""
                if args.wait and not args.dry_run:
                    for d in docs:
                        if d.get("kind") == "Deployment":
                            dep = d["metadata"]["name"]
                            rp = kctl(args.kubeconfig, ["-n", ns, "rollout", "status", f"deployment/{dep}", "--timeout=240s"], capture=True)
                            if rp.returncode != 0:
                                return cid, ns, False, (rp.stderr or rp.stdout).strip()[:300], ""
                return cid, ns, True, "ok", hashlib.sha256(flag.encode()).hexdigest()[:12]
            except Exception as exc:
                return cid, ns, False, str(exc), ""

        ok_items, fail_items = [], []
        with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.parallel)) as ex:
            for cid, ns, ok, msg, fsha in ex.map(apply_one, cids):
                if ok:
                    ok_items.append({"challenge_id": cid, "namespace": ns, "flag_sha256_12": fsha})
                else:
                    fail_items.append({"challenge_id": cid, "namespace": ns, "error": msg})
        print(
            json.dumps(
                {
                    "ok": len(fail_items) == 0,
                    "dry_run": args.dry_run,
                    "namespace": unique_ns[0] if len(unique_ns) == 1 else "per-challenge",
                    "namespaces": unique_ns,
                    "service_type": args.service_type,
                    "acl_id": acl_id,
                    "acr_secret_source": auth_src,
                    "total": len(cids),
                    "succeeded": len(ok_items),
                    "failed": len(fail_items),
                    "deployed": ok_items,
                    "failures": fail_items[:20],
                },
                indent=2,
                ensure_ascii=False,
            )
        )
        return 0 if not fail_items else 1

    if args.cmd == "destroy":
        cids = select_targets(catalog, args)
        if not cids and not args.delete_namespace:
            raise SystemExit("[ack-bundle] specify --challenge, --category, --suite, --all, or --delete-namespace")
        ns_by_cid = {
            cid: resolve_target_namespace(catalog[cid]["manifest"], cid, args.namespace, args.namespace_prefix)
            for cid in cids
        }
        unique_ns = list(dict.fromkeys(ns_by_cid.values())) if cids else ([args.namespace] if args.namespace and args.namespace != "auto" else [])

        def del_one(cid: str) -> tuple[str, bool, str]:
            ns = ns_by_cid[cid]
            try:
                docs = render_challenge_docs(
                    catalog[cid]["manifest"],
                    "flag{teardown}",
                    ns,
                    "ClusterIP",
                    "",
                    "",
                    DEFAULT_PULL_SECRET,
                    include_namespace=False,
                    cid=cid,
                )
                yml = yaml.safe_dump_all(docs, sort_keys=False, allow_unicode=True)
                p = kctl(args.kubeconfig, ["delete", "-f", "-", "--ignore-not-found=true"], stdin_text=yml, capture=True)
                return cid, p.returncode == 0, (p.stderr or p.stdout).strip()[:200]
            except Exception as exc:
                return cid, False, str(exc)

        failed = []
        with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.parallel)) as ex:
            for cid, ok, msg in ex.map(del_one, cids):
                if not ok:
                    failed.append({"challenge_id": cid, "error": msg})
        protected_ns = {"default", "kube-system", "kube-public", "kube-node-lease", "arena-system", "arena-agents"}
        deleted_ns = []
        if args.delete_namespace:
            for ns in unique_ns:
                if ns and ns not in protected_ns:
                    kctl(args.kubeconfig, ["delete", "namespace", ns, "--ignore-not-found=true"], capture=True)
                    deleted_ns.append(ns)
        print(json.dumps({"ok": len(failed) == 0, "namespaces": unique_ns, "deleted_namespaces": deleted_ns, "deleted": len(cids) - len(failed), "failed": failed[:10]}, indent=2))
        return 0 if not failed else 1

    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (ValueError, RuntimeError, FileNotFoundError) as exc:
        print(f"[ack-bundle] ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
PY
