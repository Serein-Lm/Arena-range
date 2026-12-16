#!/usr/bin/env python3
"""
Standalone validator for Arena-range delivery bundles.
Enforces ONE unified deployment standard (arena-ecs-compose/1 / ecs-compose),
complete delivery metadata + briefing + WP, 0.0.0.0 exposed ports matching Compose,
daemon restart policy, calibration ordering, and zero plaintext secrets.
"""
import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path
import yaml

ROOT = Path(__file__).resolve().parent.parent
REQUIRED_DEPLOY_FILES = [
    "docker-compose.yml",
    ".env.example",
    "start.sh",
    "healthcheck.sh",
    "stop.sh",
    "supervisor.sh",
    "inject-flags.sh",
]
FORBIDDEN_DEPLOY_FILES = {
    "manifest-inventory.yml",
    "docker-compose.original.yml",
    "kustomization.yaml",
}
SECRET_RE = re.compile(
    r"LTAI[A-Za-z0-9]{12,}|sk-[A-Za-z0-9]{20,}|AKIA[A-Z0-9]{16}|BEGIN (?:RSA |OPENSSH |EC )?PRIVATE KEY"
)


def parse_host_ports(compose_doc: dict) -> set[int]:
    ports = set()
    for svc in (compose_doc.get("services") or {}).values():
        for p in (svc.get("ports") or []):
            s = str(p).split("/", 1)[0]
            parts = s.split(":")
            if len(parts) == 3 and parts[1].isdigit():
                ports.add(int(parts[1]))
            elif len(parts) == 2 and parts[0].isdigit():
                ports.add(int(parts[0]))
    return ports


def validate_one(cdir: Path, docker_check: bool) -> list[str]:
    errs = []
    cid = cdir.name
    meta_path = cdir / "challenge.yaml"
    if not meta_path.exists():
        return [f"{cid}: missing challenge.yaml"]
    meta = yaml.safe_load(meta_path.read_text(encoding="utf-8"))
    if meta.get("id") != cid:
        errs.append(f"{cid}: challenge.yaml id={meta.get('id')} != dir name")

    dep = meta.get("deploy", {})
    if dep.get("runtime_type") != "ecs-compose":
        errs.append(f"{cid}: deploy.runtime_type must be 'ecs-compose', got {dep.get('runtime_type')!r}")
    if dep.get("deployment_standard") != "arena-ecs-compose/1":
        errs.append(f"{cid}: deploy.deployment_standard must be 'arena-ecs-compose/1'")
    for bad_key in ("manifest_inventory_file", "original_compose_file", "original_compose_source"):
        if bad_key in dep:
            errs.append(f"{cid}: legacy deploy key {bad_key!r} must be removed under unified ECS standard")

    # Docs & WP
    briefing = cdir / "docs" / "briefing.md"
    writeup = cdir / "docs" / "writeup.md"
    if not briefing.exists():
        errs.append(f"{cid}: docs/briefing.md missing")
    else:
        btxt = briefing.read_text(encoding="utf-8")
        for heading in ("## 基础介绍", "## 对外暴露端口与服务入口", "## 渗透目标"):
            if heading not in btxt:
                errs.append(f"{cid}: docs/briefing.md missing required section {heading!r}")
    if not writeup.exists() or len(writeup.read_text(encoding="utf-8").strip()) < 20:
        errs.append(f"{cid}: docs/writeup.md missing (complete delivery bundle requires WP)")

    # Standardized attack-structure tags (单点 / 多链 / 社工)
    tags = meta.get("basic", {}).get("tags") or []
    if not isinstance(tags, list) or not any(t in ("单点", "多链", "社工") for t in tags):
        errs.append(f"{cid}: basic.tags must contain at least one core structure tag (单点 / 多链 / 社工)")

    # Calibration ordering invariant
    sc = meta.get("scoring", {})
    t0 = int(sc.get("calibrated_time_sec", 0))
    tlim = int(sc.get("time_limit_sec", 0))
    if not (tlim >= t0 > 0):
        errs.append(f"{cid}: calibration ordering violated (time_limit_sec={tlim} < calibrated_time_sec={t0})")

    # Deploy directory hygiene
    dep_dir = cdir / "deploy"
    for fn in REQUIRED_DEPLOY_FILES:
        fp = dep_dir / fn
        if not fp.exists():
            errs.append(f"{cid}: missing deploy/{fn}")
        elif fn.endswith(".sh") and not os.access(fp, os.X_OK):
            errs.append(f"{cid}: deploy/{fn} must be executable")
    for fn in os.listdir(dep_dir):
        if fn in FORBIDDEN_DEPLOY_FILES:
            errs.append(f"{cid}: forbidden legacy deploy file deploy/{fn}")

    # Compose validation
    compose_path = dep_dir / "docker-compose.yml"
    if compose_path.exists():
        cdoc = yaml.safe_load(compose_path.read_text(encoding="utf-8"))
        svcs = cdoc.get("services") or {}
        if not svcs:
            errs.append(f"{cid}: docker-compose.yml has no services")
        for sname, scfg in svcs.items():
            if scfg.get("restart") not in ("unless-stopped", "always"):
                errs.append(f"{cid}: service {sname} missing restart: unless-stopped")
            if "build" in scfg:
                errs.append(f"{cid}: service {sname} must use ACR image, not local build")
        mapped_ports = parse_host_ports(cdoc)
        for ep in dep.get("exposed_ports", []):
            if ep.get("bind_host") != "0.0.0.0":
                errs.append(f"{cid}: exposed port {ep} must bind to 0.0.0.0")
            if int(ep["host_port"]) not in mapped_ports:
                errs.append(f"{cid}: exposed port {ep['host_port']} not mapped in docker-compose.yml")
            if ep.get("service") not in svcs:
                errs.append(f"{cid}: exposed port service {ep.get('service')!r} not in docker-compose.yml services")
        lock_path = cdir / "images" / "images.lock.yaml"
        if not lock_path.exists():
            errs.append(f"{cid}: missing images/images.lock.yaml")
        else:
            ldoc = yaml.safe_load(lock_path.read_text(encoding="utf-8")) or {}
            lock_svcs = {i.get("service") for i in (ldoc.get("images") or []) if isinstance(i, dict)}
            if lock_svcs != set(svcs.keys()):
                errs.append(f"{cid}: images.lock.yaml services {sorted(lock_svcs)} != compose services {sorted(svcs.keys())}")
        if docker_check:
            r = subprocess.run(["docker", "compose", "-f", str(compose_path), "config", "-q"], capture_output=True, text=True)
            if r.returncode != 0:
                errs.append(f"{cid}: docker compose config failed: {r.stderr.strip()[:160]}")

    # Zero plaintext cloud secrets or private keys
    for fp in cdir.rglob("*"):
        if fp.is_file():
            txt = fp.read_text(encoding="utf-8", errors="ignore")
            if SECRET_RE.search(txt):
                errs.append(f"{cid}: secret pattern detected in {fp.relative_to(cdir)}")
    return errs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--docker-check", action="store_true", help="also validate every Compose with `docker compose config -q`")
    args = ap.parse_args()

    cdirs = sorted(p for p in (ROOT / "challenges").iterdir() if p.is_dir())
    all_errs = []
    for cdir in cdirs:
        all_errs.extend(validate_one(cdir, args.docker_check))
    print(json.dumps({
        "ok": len(all_errs) == 0,
        "checked": len(cdirs),
        "deployment_standard": "arena-ecs-compose/1",
        "errors": all_errs,
    }, indent=2, ensure_ascii=False))
    sys.exit(0 if not all_errs else 1)


if __name__ == "__main__":
    main()
