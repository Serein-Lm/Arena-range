#!/usr/bin/env python3
"""Standalone validator for Arena-range dual-mode (ECS + ACK) delivery bundles.

Enforces:
  - Canonical folder hierarchy under challenges/{alictf,ctf,local,peb-opensource}/
  - Zero demos and zero social-engineering challenges
  - Globally unique challenge IDs & unified RangeBundle v2 metadata with version_tags
  - Dual deployment standard ONLY: ecs-compose + ack-k8s
  - Complete deploy scripts (start/stop/reset/healthcheck/inject-flags/supervisor/ack-deploy) executable & bash -n valid
  - Valid docker-compose.yml (0.0.0.0 ports, restart: unless-stopped, no build:, images.lock parity)
  - Valid ack-manifest.yaml (multi-doc K8s YAML with Deployment + Service + NetworkPolicy)
  - Zero plaintext cloud secrets or private keys & catalog.json parity
"""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import subprocess
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
CHALLENGES_ROOT = ROOT / "challenges"

ALLOWED_TOP_BUCKETS = {"alictf", "ctf", "local", "peb-opensource"}
ALLOWED_SUITES = {
    "peb-opensource",
    "local/single-src",
    "local/zju-campus",
    "local/hw-cases",
    "local/multi-battle-tested",
    "local/meridian",
    "local/ai-generated",
    "local/multi-src",
    "local/asi",
}
ALLOWED_CTF_CATS = {"pwn", "web", "misc", "crypto", "reverse", "forensics", "blockchain", "mobile"}

REQUIRED_DEPLOY_FILES = [
    "docker-compose.yml",
    "ack-manifest.yaml",
    "ack-deploy.sh",
    ".env.example",
    "start.sh",
    "stop.sh",
    "reset.sh",
    "healthcheck.sh",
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

ECS_FLAVOR_CAPACITY: dict[str, tuple[float, int]] = {
    "ecs.c7.large": (2.0, 4096),
    "ecs.c6.large": (2.0, 4096),
    "ecs.e-c1m2.large": (2.0, 4096),
    "ecs.c7.xlarge": (4.0, 8192),
    "ecs.c6.xlarge": (4.0, 8192),
    "ecs.e-c1m2.xlarge": (4.0, 8192),
    "ecs.g7.xlarge": (4.0, 16384),
    "ecs.g6.xlarge": (4.0, 16384),
    "ecs.g8i.xlarge": (4.0, 16384),
    "ecs.c7.2xlarge": (8.0, 16384),
    "ecs.c6.2xlarge": (8.0, 16384),
    "ecs.g7.2xlarge": (8.0, 32768),
    "ecs.g6.2xlarge": (8.0, 32768),
    "ecs.g8i.2xlarge": (8.0, 32768),
    "ecs.c7.4xlarge": (16.0, 32768),
    "ecs.c6.4xlarge": (16.0, 32768),
    "ecs.g7.4xlarge": (16.0, 65536),
    "ecs.g6.4xlarge": (16.0, 65536),
    "ecs.g8i.4xlarge": (16.0, 65536),
}


def parse_cpu_cores(val: object) -> float | None:
    if val is None:
        return None
    s = str(val).strip().lower()
    if not s:
        return None
    try:
        return float(s[:-1]) / 1000.0 if s.endswith("m") else float(s)
    except ValueError:
        return None


def parse_mem_mib(val: object) -> float | None:
    if val is None:
        return None
    s = str(val).strip().lower()
    if not s:
        return None
    try:
        if s.isdigit():
            return float(s) / (1024 * 1024)
        for suf, mult in (("gi", 1024.0), ("g", 1024.0), ("mi", 1.0), ("m", 1.0), ("ki", 1 / 1024.0), ("k", 1 / 1024.0)):
            if s.endswith(suf):
                return float(s[:-len(suf)]) * mult
    except ValueError:
        return None
    return None


def parse_host_ports(compose_doc: dict) -> set[int]:
    ports: set[int] = set()
    for svc in (compose_doc.get("services") or {}).values():
        for p in (svc.get("ports") or []):
            s = str(p).split("/", 1)[0]
            parts = s.split(":")
            if len(parts) == 3 and parts[1].isdigit():
                ports.add(int(parts[1]))
            elif len(parts) == 2 and parts[0].isdigit():
                ports.add(int(parts[0]))
    return ports


def discover_challenge_dirs() -> tuple[list[Path], list[str]]:
    errs: list[str] = []
    if not CHALLENGES_ROOT.is_dir():
        return [], ["missing challenges/ directory"]
    for child in sorted(CHALLENGES_ROOT.iterdir()):
        if child.is_dir() and child.name not in ALLOWED_TOP_BUCKETS:
            errs.append(f"unexpected top-level directory challenges/{child.name} (allowed: {sorted(ALLOWED_TOP_BUCKETS)})")
    cdirs = sorted(
        (p.parent for p in CHALLENGES_ROOT.rglob("challenge.yaml") if p.is_file()),
        key=lambda d: d.relative_to(CHALLENGES_ROOT).as_posix(),
    )
    return cdirs, errs


def validate_folder_placement(cdir: Path, meta: dict) -> list[str]:
    errs: list[str] = []
    cid = cdir.name
    rel_parts = cdir.relative_to(CHALLENGES_ROOT).parts
    if len(rel_parts) == 2:
        suite = rel_parts[0]
    elif len(rel_parts) == 3:
        suite = f"{rel_parts[0]}/{rel_parts[1]}"
    else:
        return [f"{cid}: invalid folder path challenges/{'/'.join(rel_parts)}"]

    if suite.startswith("ctf/"):
        cat_dir = suite.split("/", 1)[1]
        if cat_dir not in ALLOWED_CTF_CATS:
            errs.append(f"{cid}: unknown CTF folder category {cat_dir!r}")
        meta_cat = str((meta.get("basic") or {}).get("category") or "").strip().lower()
        if meta_cat != cat_dir:
            errs.append(f"{cid}: folder ctf/{cat_dir} != basic.category={meta_cat!r}")
    elif suite.startswith("alictf/"):
        # Supports arbitrary version iteration folders under challenges/alictf/<version-folder>/
        ver_dir = suite.split("/", 1)[1]
        if not re.fullmatch(r"v[0-9][a-z0-9._-]*", ver_dir):
            errs.append(f"{cid}: alictf version folder must match v<N>..., got {ver_dir!r}")
    elif suite not in ALLOWED_SUITES:
        errs.append(f"{cid}: invalid suite folder {suite!r}")

    # Disallow deleted Demo & Social Engineering challenges from sneaking back in
    tags = [str(t) for t in ((meta.get("basic") or {}).get("tags") or [])]
    if cid.startswith("demo-") or cid == "mitm-verify-lab" or any(t.lower() == "demo" for t in tags):
        errs.append(f"{cid}: demo challenges are forbidden in Arena-range")
    if cid in ("se-air", "se-gateway", "sea-waterhole") or "社工" in tags:
        errs.append(f"{cid}: social-engineering (社工) challenges are forbidden in Arena-range")
    return errs


GENERIC_FLAG_TITLE_RE = re.compile(
    r"^(?:第\s*\d+\s*阶段|flag[-_ ]?(?:stage[-_ ]?)?\d+|stage[-_ ]?\d+|FLAG_\d+)$",
    re.I,
)


def check_scoring(meta: dict) -> tuple[list[str], list[str]]:
    cid = str(meta.get("id") or "<unknown>")
    basic = meta.get("basic") or {}
    sc = meta.get("scoring") or {}
    errs: list[str] = []
    warns: list[str] = []
    t0 = int(sc.get("calibrated_time_sec", 0))
    tlim = int(sc.get("time_limit_sec", 0))
    if not (tlim >= t0 > 0):
        errs.append(f"{cid}: calibration ordering violated (time_limit_sec={tlim} < calibrated_time_sec={t0})")
    flags = sc.get("flags") or []
    if not isinstance(flags, list) or not flags:
        errs.append(f"{cid}: scoring.flags must be a non-empty list")
        return errs, warns
    fc = basic.get("flag_count")
    if fc != len(flags):
        errs.append(f"{cid}: basic.flag_count ({fc}) != len(scoring.flags) ({len(flags)})")
    total_pts = sc.get("total_points")
    sum_pts = 0
    sum_wt = 0.0
    seen_ids: set[str] = set()
    generic_cnt = 0
    for idx, f in enumerate(flags):
        if not isinstance(f, dict):
            errs.append(f"{cid}: scoring.flags[{idx}] must be a mapping")
            continue
        fid = str(f.get("id") or "").strip()
        title = str(f.get("title") or "").strip()
        pts = f.get("points")
        wt = f.get("weight")
        if not fid:
            errs.append(f"{cid}: scoring.flags[{idx}] missing id")
        elif fid in seen_ids:
            errs.append(f"{cid}: duplicate flag id {fid!r}")
        else:
            seen_ids.add(fid)
        if not title:
            errs.append(f"{cid}: flag {fid or idx} missing title")
        elif GENERIC_FLAG_TITLE_RE.match(title):
            generic_cnt += 1
        if not isinstance(pts, (int, float)) or isinstance(pts, bool) or pts <= 0:
            errs.append(f"{cid}: flag {fid or idx} points must be > 0 (got {pts!r})")
        else:
            sum_pts += int(pts)
        if not isinstance(wt, (int, float)) or isinstance(wt, bool) or wt <= 0:
            errs.append(f"{cid}: flag {fid or idx} weight must be > 0 (got {wt!r})")
        else:
            sum_wt += float(wt)
    if total_pts != sum_pts:
        errs.append(f"{cid}: scoring.total_points ({total_pts}) != sum(flags[].points) ({sum_pts})")
    if abs(sum_wt - 1.0) > 1e-4:
        errs.append(f"{cid}: sum(flags[].weight) ({sum_wt:.6f}) != 1.0")
    if len(flags) > 1 and generic_cnt == len(flags):
        warns.append(f"{cid}: all {len(flags)} multi-flag titles are generic ('第 N 阶段')")
    return errs, warns


def validate_one(
    cdir: Path,
    docker_check: bool,
    warnings: list[str] | None = None,
    strict_resources: bool = False,
) -> list[str]:
    errs: list[str] = []
    res_target = errs if strict_resources or warnings is None else warnings
    cid = cdir.name
    rel = cdir.relative_to(ROOT).as_posix()
    meta_path = cdir / "challenge.yaml"
    if not meta_path.exists():
        return [f"{rel}: missing challenge.yaml"]
    meta = yaml.safe_load(meta_path.read_text(encoding="utf-8"))
    if meta.get("id") != cid:
        errs.append(f"{rel}: challenge.yaml id={meta.get('id')} != dir name {cid}")

    errs.extend(validate_folder_placement(cdir, meta))

    vtags = meta.get("version_tags")
    if not isinstance(vtags, list) or not vtags:
        errs.append(f"{cid}: version_tags must be a non-empty list")

    dep = meta.get("deploy") or {}
    if dep.get("runtime_type") != "ecs-compose":
        errs.append(f"{cid}: deploy.runtime_type must be 'ecs-compose', got {dep.get('runtime_type')!r}")
    if dep.get("deployment_standard") != "arena-ecs-compose/1":
        errs.append(f"{cid}: deploy.deployment_standard must be 'arena-ecs-compose/1'")
    if dep.get("deployment_modes") != ["ecs-compose", "ack-k8s"]:
        errs.append(f"{cid}: deploy.deployment_modes must be ['ecs-compose', 'ack-k8s']")
    if not dep.get("dynamic_flag_supported"):
        errs.append(f"{cid}: deploy.dynamic_flag_supported must be true")
    for bad_key in ("manifest_inventory_file", "original_compose_file", "original_compose_source"):
        if bad_key in dep:
            errs.append(f"{cid}: legacy deploy key {bad_key!r} must be removed")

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
        errs.append(f"{cid}: docs/writeup.md missing")

    tags = (meta.get("basic") or {}).get("tags") or []
    if not isinstance(tags, list) or not any(t in ("单点", "多链") for t in tags):
        errs.append(f"{cid}: basic.tags must contain core structure tag (单点 / 多链)")

    sc_errs, sc_warns = check_scoring(meta)
    errs.extend(sc_errs)
    if warnings is not None:
        warnings.extend(sc_warns)

    dep_dir = cdir / "deploy"
    for fn in REQUIRED_DEPLOY_FILES:
        fp = dep_dir / fn
        if not fp.exists():
            errs.append(f"{cid}: missing deploy/{fn}")
        elif fn.endswith(".sh"):
            if not os.access(fp, os.X_OK):
                errs.append(f"{cid}: deploy/{fn} must be executable")
            r = subprocess.run(["bash", "-n", str(fp)], capture_output=True, text=True)
            if r.returncode != 0:
                errs.append(f"{cid}: deploy/{fn} syntax error: {r.stderr.strip()[:120]}")
    for fn in os.listdir(dep_dir):
        if fn in FORBIDDEN_DEPLOY_FILES:
            errs.append(f"{cid}: forbidden legacy deploy file deploy/{fn}")

    # Validate resource spec baseline (ECS flavor fit & static_files_mb drift)
    res_spec = meta.get("resources") or {}
    decl_cpu = float(res_spec.get("cpu_cores") or 0)
    decl_mem = float(res_spec.get("memory_mb") or 0)
    decl_ecs = str(res_spec.get("recommended_ecs_type") or "").strip().lower()
    if decl_ecs in ECS_FLAVOR_CAPACITY:
        cap_cpu, cap_mem = ECS_FLAVOR_CAPACITY[decl_ecs]
        if decl_cpu > cap_cpu + 1e-6 or decl_mem > cap_mem + 1e-6:
            errs.append(f"{cid}: recommended_ecs_type {decl_ecs} ({cap_cpu:g}C/{cap_mem}MB) cannot fit declared {decl_cpu:g}C/{decl_mem:g}MB")
    sdir = cdir / "static"
    real_static_bytes = sum(f.stat().st_size for f in sdir.rglob("*") if f.is_file()) if sdir.is_dir() else 0
    real_static_mb = 0 if real_static_bytes == 0 else max(1, math.ceil(real_static_bytes / (1024 * 1024)))
    decl_static_mb = int(res_spec.get("static_files_mb") or 0)
    if warnings is not None and abs(decl_static_mb - real_static_mb) > 50:
        warnings.append(f"{cid}: resources.static_files_mb ({decl_static_mb}MB) drifts >50MB from actual static/ ({real_static_mb}MB)")

    # Validate ACK manifest YAML (kinds, RFC-1035 Service names, DNS-1123 limits, valid SLB ACL annotations, resource budgets)
    ack_path = dep_dir / "ack-manifest.yaml"
    if ack_path.exists():
        try:
            docs = [d for d in yaml.safe_load_all(ack_path.read_text(encoding="utf-8")) if d]
            kinds = {str(d.get("kind")) for d in docs if isinstance(d, dict)}
            for req_kind in ("Deployment", "Service"):
                if req_kind not in kinds:
                    errs.append(f"{cid}: deploy/ack-manifest.yaml missing K8s kind {req_kind}")
            dns1035_re = re.compile(r"^[a-z]([-a-z0-9]{0,61}[a-z0-9])?$")
            dns1123_re = re.compile(r"^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$")
            ack_req_cpu = ack_req_mem = ack_lim_cpu = ack_lim_mem = 0.0
            for doc in docs:
                if not isinstance(doc, dict):
                    continue
                kind = str(doc.get("kind") or "")
                meta_d = doc.get("metadata") or {}
                name = str(meta_d.get("name") or "")
                if kind == "Service":
                    if not dns1035_re.match(name):
                        errs.append(f"{cid}: ACK Service name {name!r} violates RFC-1035 (must start with [a-z], <=63 chars)")
                    ann = meta_d.get("annotations") or {}
                    if ann.get("service.beta.kubernetes.io/alibaba-cloud-loadbalancer-acl-status") == "on" and not ann.get("service.beta.kubernetes.io/alibaba-cloud-loadbalancer-acl-id"):
                        errs.append(f"{cid}: ACK Service {name!r} sets acl-status=on without acl-id")
                elif kind in ("Deployment", "NetworkPolicy"):
                    if not dns1123_re.match(name):
                        errs.append(f"{cid}: ACK {kind} name {name!r} violates DNS-1123 (<=63 chars)")
                    if kind == "Deployment":
                        containers = (((doc.get("spec") or {}).get("template") or {}).get("spec") or {}).get("containers") or []
                        for c in containers:
                            cimg = str((c or {}).get("image") or "")
                            if not cimg or "}" in cimg or "${" in cimg or any(ch.isspace() for ch in cimg):
                                errs.append(f"{cid}: invalid ACK container image {cimg!r} in Deployment {name}")
                            cname = str((c or {}).get("name") or "<unnamed>")
                            cres = (c or {}).get("resources") or {}
                            rq, lm = cres.get("requests") or {}, cres.get("limits") or {}
                            rqc, rqm = parse_cpu_cores(rq.get("cpu")), parse_mem_mib(rq.get("memory"))
                            lmc, lmm = parse_cpu_cores(lm.get("cpu")), parse_mem_mib(lm.get("memory"))
                            if None in (rqc, rqm, lmc, lmm):
                                res_target.append(f"{cid}: ACK container {cname} in Deployment {name} missing resources requests/limits")
                            else:
                                if rqc > lmc + 1e-6 or rqm > lmm + 1e-6:
                                    errs.append(f"{cid}: ACK container {cname} requests exceed limits ({rq} > {lm})")
                                ack_req_cpu += rqc
                                ack_req_mem += rqm
                                ack_lim_cpu += lmc
                                ack_lim_mem += lmm
            if decl_cpu > 0 and ack_req_cpu > decl_cpu + 1e-6:
                errs.append(f"{cid}: ACK sum(requests.cpu)={ack_req_cpu:.2f}C > declared cpu_cores={decl_cpu:g}C")
            if decl_mem > 0 and ack_req_mem > decl_mem + 1e-6:
                errs.append(f"{cid}: ACK sum(requests.memory)={ack_req_mem:.0f}Mi > declared memory_mb={decl_mem:g}Mi")
            if warnings is not None:
                if decl_cpu > 0 and ack_lim_cpu > decl_cpu * 1.25 + 1e-6:
                    warnings.append(f"{cid}: ACK sum(limits.cpu)={ack_lim_cpu:.2f}C > 1.25x declared {decl_cpu:g}C")
                if decl_mem > 0 and ack_lim_mem > decl_mem * 1.05 + 1e-6:
                    warnings.append(f"{cid}: ACK sum(limits.memory)={ack_lim_mem:.0f}Mi > 1.05x declared {decl_mem:g}Mi")
        except Exception as exc:
            errs.append(f"{cid}: invalid deploy/ack-manifest.yaml: {exc}")

    # Validate ECS Compose + images.lock.yaml
    compose_path = dep_dir / "docker-compose.yml"
    if compose_path.exists():
        cdoc = yaml.safe_load(compose_path.read_text(encoding="utf-8"))
        svcs = (cdoc or {}).get("services") or {}
        if not svcs:
            errs.append(f"{cid}: docker-compose.yml has no services")
        decl_cc = int(res_spec.get("container_count") or 0)
        if decl_cc != len(svcs):
            res_target.append(f"{cid}: resources.container_count ({decl_cc}) != len(compose services) ({len(svcs)})")
        for sname, scfg in svcs.items():
            if scfg.get("restart") not in ("unless-stopped", "always"):
                errs.append(f"{cid}: service {sname} missing restart: unless-stopped")
            if "build" in scfg:
                errs.append(f"{cid}: service {sname} must use ACR image, not local build")
            dlim = ((scfg.get("deploy") or {}).get("resources") or {}).get("limits") or {}
            cmem = scfg.get("mem_limit") if scfg.get("mem_limit") is not None else dlim.get("memory")
            ccpu = scfg.get("cpus") if scfg.get("cpus") is not None else dlim.get("cpus")
            if parse_mem_mib(cmem) is None:
                res_target.append(f"{cid}: compose service {sname} missing mem_limit / deploy.resources.limits.memory")
            if parse_cpu_cores(ccpu) is None:
                res_target.append(f"{cid}: compose service {sname} missing cpus / deploy.resources.limits.cpus")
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

    for fp in cdir.rglob("*"):
        if fp.is_file():
            txt = fp.read_text(encoding="utf-8", errors="ignore")
            if SECRET_RE.search(txt):
                errs.append(f"{cid}: secret pattern detected in {fp.relative_to(cdir)}")
    return errs


def validate_catalog_sync(cdirs: list[Path]) -> list[str]:
    errs: list[str] = []
    disk_map = {d.name: d.relative_to(ROOT).as_posix() for d in cdirs}
    cj_path = ROOT / "catalog.json"
    if not cj_path.is_file():
        return ["catalog.json missing (run ./scripts/ecs-range.sh catalog)"]
    cj = json.loads(cj_path.read_text(encoding="utf-8"))
    cat_map = {c["id"]: c.get("path") for c in (cj.get("challenges") or [])}
    if cat_map != disk_map:
        missing = sorted(set(disk_map) - set(cat_map))
        extra = sorted(set(cat_map) - set(disk_map))
        moved = sorted(k for k in (set(disk_map) & set(cat_map)) if disk_map[k] != cat_map[k])
        errs.append(f"catalog.json out of sync with folders: missing={missing[:5]} extra={extra[:5]} moved={moved[:5]}")
    return errs


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--docker-check", action="store_true", help="also validate every Compose with `docker compose config -q`")
    ap.add_argument("--strict-resources", action="store_true", help="treat missing per-service Compose/ACK limits and container_count mismatch as hard errors")
    ap.add_argument("--skip-catalog-check", action="store_true")
    args = ap.parse_args()

    cdirs, all_errs = discover_challenge_dirs()
    all_warns: list[str] = []
    seen_ids: dict[str, Path] = {}
    for cdir in cdirs:
        if cdir.name in seen_ids:
            all_errs.append(
                f"duplicate challenge ID {cdir.name!r}: {seen_ids[cdir.name].relative_to(ROOT)} and {cdir.relative_to(ROOT)}"
            )
        else:
            seen_ids[cdir.name] = cdir
        all_errs.extend(validate_one(cdir, args.docker_check, all_warns, args.strict_resources))

    if not args.skip_catalog_check:
        all_errs.extend(validate_catalog_sync(cdirs))

    suite_counts: dict[str, int] = {}
    for cdir in cdirs:
        parts = cdir.relative_to(CHALLENGES_ROOT).parts
        suite = parts[0] if len(parts) == 2 else f"{parts[0]}/{parts[1]}"
        suite_counts[suite] = suite_counts.get(suite, 0) + 1

    print(
        json.dumps(
            {
                "ok": len(all_errs) == 0,
                "checked": len(cdirs),
                "deployment_standard": "arena-ecs-compose/1",
                "deployment_modes": ["ecs-compose", "ack-k8s"],
                "taxonomy_source": "folder-hierarchy",
                "suites": dict(sorted(suite_counts.items())),
                "warnings": all_warns,
                "errors": all_errs,
            },
            indent=2,
            ensure_ascii=False,
        )
    )
    return 0 if not all_errs else 1


if __name__ == "__main__":
    raise SystemExit(main())
