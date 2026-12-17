#!/usr/bin/env bash
# Self-contained One-Click Clean-ECS (Docker Compose) Bundle Deployer for Arena Delivery Packages.
# Zero platform dependency — works immediately after extracting any Arena delivery tarball.
#
# Quick Examples:
#   ./ecs-bundle-deploy.sh list
#   ./ecs-bundle-deploy.sh start --challenge alpacahack-2024-pwn-ideabook --acr-env ./acr.env
#   ACR_USERNAME=... ACR_PASSWORD=... ./ecs-bundle-deploy.sh start --category pwn --flag-seed demo2026
#   ./ecs-bundle-deploy.sh healthcheck --challenge alpacahack-2024-pwn-ideabook
#   ./ecs-bundle-deploy.sh status
#   ./ecs-bundle-deploy.sh stop --all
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
import hashlib
import json
import os
import secrets
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

import yaml

BUNDLE_ROOT = Path(sys.argv[1]).resolve()
ARGV = sys.argv[2:]

DEFAULT_ACR_REGION = os.environ.get("ARENA_ACR_REGION", "cn-beijing")
DEFAULT_ACR_INSTANCE = os.environ.get("ARENA_ACR_INSTANCE_ID", "cri-afb9xltvar353i4c")
DEFAULT_ACR_REGISTRY = os.environ.get(
    "ARENA_ACR_REGISTRY", "alictf-agent2027-registry.cn-beijing.cr.aliyuncs.com"
)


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
        k = k.strip()
        v = v.strip().strip("'\"")
        if k in ("ACR_USERNAME", "ACR_PASSWORD", "ARENA_ACR_REGISTRY", "ARENA_ACR_REGION", "ARENA_ACR_INSTANCE_ID"):
            os.environ.setdefault(k, v)


def discover_challenges() -> dict[str, dict[str, Any]]:
    found: dict[str, dict[str, Any]] = {}
    for root in (BUNDLE_ROOT / "challenges", BUNDLE_ROOT):
        if not root.is_dir():
            continue
        for cf in sorted(root.rglob("docker-compose.yml"), key=lambda p: p.as_posix()):
            if not cf.is_file():
                continue
            cdir = cf.parent.parent if cf.parent.name == "deploy" else cf.parent
            cid = cdir.name
            if cid in found:
                continue
            cat, ports, reg = "", [], ""
            ch_yaml = cdir / "challenge.yaml"
            if ch_yaml.is_file():
                try:
                    spec = yaml.safe_load(ch_yaml.read_text(encoding="utf-8")) or {}
                    cat = str((spec.get("basic") or {}).get("category") or "").lower()
                    for ep in (spec.get("deploy") or {}).get("exposed_ports") or []:
                        ports.append(f"0.0.0.0:{ep.get('host_port')}->{ep.get('container_port')}/{ep.get('protocol', 'tcp')}")
                except Exception:
                    pass
            lock_f = cdir / "images" / "images.lock.yaml"
            if lock_f.is_file():
                try:
                    ld = yaml.safe_load(lock_f.read_text(encoding="utf-8")) or {}
                    imgs = ld.get("images") or []
                    if imgs and isinstance(imgs[0], dict):
                        im = str(imgs[0].get("acr_image") or "")
                        if "/" in im:
                            reg = im.split("/", 1)[0]
                except Exception:
                    pass
            found[cid] = {
                "id": cid,
                "dir": cdir,
                "deploy_dir": cf.parent,
                "compose": cf,
                "category": cat,
                "ports": ports,
                "registry": reg or DEFAULT_ACR_REGISTRY,
            }
    return found


def build_ephemeral_docker_cfg(registry: str) -> tuple[Path | None, str]:
    """Create a 0700 ephemeral DOCKER_CONFIG directory without touching ~/.docker/config.json."""
    user = os.environ.get("ACR_USERNAME", "").strip()
    pwd = os.environ.get("ACR_PASSWORD", "").strip()
    src = ""
    if user and pwd:
        src = "acr-env"
    elif shutil.which("aliyun-vault"):
        clean = {k: v for k, v in os.environ.items() if k.lower() not in ("http_proxy", "https_proxy", "all_proxy")}
        p = subprocess.run(
            [
                "aliyun-vault",
                "run",
                "cr",
                "GetAuthorizationToken",
                "--RegionId",
                os.environ.get("ARENA_ACR_REGION", DEFAULT_ACR_REGION),
                "--InstanceId",
                os.environ.get("ARENA_ACR_INSTANCE_ID", DEFAULT_ACR_INSTANCE),
            ],
            env=clean,
            capture_output=True,
            text=True,
        )
        if p.returncode == 0:
            tok = json.loads(p.stdout or "{}")
            user = str(tok.get("TempUsername") or "")
            pwd = str(tok.get("AuthorizationToken") or "")
            if user and pwd:
                src = "aliyun-vault"
    if not (user and pwd):
        return None, "host-docker-config"

    base_dir = "/dev/shm" if os.path.isdir("/dev/shm") and os.access("/dev/shm", os.W_OK) else None
    td = Path(tempfile.mkdtemp(prefix="arena-ecs-docker-", dir=base_dir))
    os.chmod(td, 0o700)
    auth = base64.b64encode(f"{user}:{pwd}".encode()).decode()
    regs = [registry]
    if "-registry." in registry and "-registry-vpc." not in registry:
        regs.append(registry.replace("-registry.", "-registry-vpc.", 1))
    cfg = {"auths": {r: {"username": user, "password": pwd, "auth": auth} for r in regs}}
    cf = td / "config.json"
    cf.write_text(json.dumps(cfg), encoding="utf-8")
    os.chmod(cf, 0o600)
    return td, src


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
                raise SystemExit(f"[ecs-bundle] unknown challenge: {t}")
            selected.append(t)
    if getattr(args, "category", ""):
        cats = {c.strip().lower() for c in args.category.split(",") if c.strip()}
        for cid, info in sorted(catalog.items()):
            if info["category"] in cats:
                selected.append(cid)
    return list(dict.fromkeys(selected))


def main() -> int:
    catalog = discover_challenges()
    ap = argparse.ArgumentParser(
        prog="ecs-bundle-deploy.sh",
        description="Self-contained One-Click Clean-ECS (Docker Compose) Bundle Deployer",
    )
    sub = ap.add_subparsers(dest="cmd", required=True)

    sp_l = sub.add_parser("list", help="List challenges in this delivery package")
    sp_l.add_argument("--category", default="")

    def add_sel(sp: argparse.ArgumentParser) -> None:
        sp.add_argument("--challenge", default="", help="Single or comma-separated challenge ID(s)")
        sp.add_argument("--category", default="", help="Comma-separated CTF categories (pwn,web,misc,...)")
        sp.add_argument("--all", action="store_true", help="All challenges in this bundle")

    sp_st = sub.add_parser("start", help="Pull from ACR and start selected challenge(s) with healthcheck")
    add_sel(sp_st)
    sp_st.add_argument("--acr-env", default="", help="Path to acr.env containing ACR_USERNAME and ACR_PASSWORD")
    sp_st.add_argument("--flag", default="", help="Explicit FLAG value (single challenge)")
    sp_st.add_argument("--flag-seed", default="", help="Deterministic seed for generating dynamic flags")
    sp_st.add_argument("--no-supervisor", action="store_true", help="Disable background auto-restart supervisor")
    sp_st.add_argument("--health-wait", type=int, default=45, help="Healthcheck timeout seconds")

    sp_hc = sub.add_parser("healthcheck", help="Run fail-closed ECS healthcheck on selected challenge(s)")
    add_sel(sp_hc)

    sp_rs = sub.add_parser("reset", help="Stop, rotate dynamic flags, and restart selected challenge(s)")
    add_sel(sp_rs)
    sp_rs.add_argument("--acr-env", default="")
    sp_rs.add_argument("--flag-seed", default="")
    sp_rs.add_argument("--no-supervisor", action="store_true")

    sp_sp = sub.add_parser("stop", help="Stop and clean runtime flags for selected challenge(s)")
    add_sel(sp_sp)

    sub.add_parser("status", help="Show running Arena challenge containers on this host")

    args = ap.parse_args(ARGV)

    if args.cmd == "list":
        cids = select_targets(catalog, argparse.Namespace(all=(not args.category), challenge="", category=args.category))
        print(f"Bundle ECS challenges ({len(cids)} / {len(catalog)} total):")
        for cid in cids:
            it = catalog[cid]
            ports = ", ".join(it["ports"]) or "-"
            print(f"  - {cid:48s}  cat={it['category'] or '-':10s}  ports={ports}")
        return 0

    if args.cmd == "status":
        p = subprocess.run(
            ["docker", "ps", "--filter", "name=arena-", "--format", "table {{.Names}}\t{{.Status}}\t{{.Ports}}"],
        )
        return p.returncode

    cids = select_targets(catalog, args)
    if not cids:
        raise SystemExit("[ecs-bundle] specify --challenge, --category, or --all")

    if args.cmd in ("start", "reset"):
        load_acr_env_file(args.acr_env)
        reg = catalog[cids[0]]["registry"]
        dcfg, auth_src = build_ephemeral_docker_cfg(reg)
        try:
            print(f"[ecs-bundle] Docker ACR auth source: {auth_src} (registry={reg})", file=sys.stderr)
            ok_list, fail_list = [], []
            for cid in cids:
                it = catalog[cid]
                env = os.environ.copy()
                if dcfg is not None:
                    env["DOCKER_CONFIG"] = str(dcfg)
                if args.no_supervisor:
                    env["ARENA_NO_SUPERVISOR"] = "1"
                if args.cmd == "start":
                    env["ARENA_HEALTH_WAIT_SEC"] = str(args.health_wait)
                    env["FLAG"] = make_flag(cid, args.flag if len(cids) == 1 else "", args.flag_seed)
                    cmd = ["bash", str(it["deploy_dir"] / "start.sh")]
                else:
                    cmd = ["bash", str(it["deploy_dir"] / "reset.sh")]
                    if args.flag_seed:
                        cmd += ["--seed", args.flag_seed]
                p = subprocess.run(cmd, env=env, capture_output=True, text=True)
                if p.returncode == 0:
                    ok_list.append({"challenge_id": cid, "ports": it["ports"]})
                else:
                    fail_list.append({"challenge_id": cid, "error": (p.stderr or p.stdout).strip()[-300:]})
            print(json.dumps({
                "ok": len(fail_list) == 0,
                "action": args.cmd,
                "acr_auth_source": auth_src,
                "total": len(cids),
                "succeeded": len(ok_list),
                "failed": len(fail_list),
                "started": ok_list[:20],
                "failures": fail_list[:20],
            }, indent=2, ensure_ascii=False))
            return 0 if not fail_list else 1
        finally:
            if dcfg is not None:
                shutil.rmtree(dcfg, ignore_errors=True)

    if args.cmd in ("healthcheck", "stop"):
        script_name = "healthcheck.sh" if args.cmd == "healthcheck" else "stop.sh"
        ok_cnt, fail_list = 0, []
        for cid in cids:
            p = subprocess.run(["bash", str(catalog[cid]["deploy_dir"] / script_name)], capture_output=True, text=True)
            if p.returncode == 0:
                ok_cnt += 1
            else:
                fail_list.append({"challenge_id": cid, "error": (p.stderr or p.stdout).strip()[-240:]})
        print(json.dumps({"ok": len(fail_list) == 0, "action": args.cmd, "total": len(cids), "succeeded": ok_cnt, "failed": len(fail_list), "failures": fail_list[:20]}, indent=2, ensure_ascii=False))
        return 0 if not fail_list else 1

    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (ValueError, RuntimeError, FileNotFoundError) as exc:
        print(f"[ecs-bundle] ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
PY
