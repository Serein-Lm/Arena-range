#!/usr/bin/env python3
"""Pluggable Delivery Bundle Converter for Arena-range.

Converts canonical Arena-range bundles (range-bundle/2, ECS + ACK dual-mode) into target
delivery formats without mutating source bundles:
  - arena-standard : Full dual-mode ECS + ACK standard bundle + MANIFEST.json
  - ecs-standalone : Clean ECS-only delivery package (Compose + start/stop/reset/healthcheck/inject-flags/supervisor)
  - ack-k8s        : Aliyun ACK Kubernetes-only delivery package (ack-manifest.yaml + ack-deploy.sh + images.lock.yaml)
  - ctf-platform   : Competition/external platform layout (challenge.json + briefing.md + writeup.md + compose + ack)
  - custom profile : Declarative YAML profile (--profile <file.yaml>) for arbitrary external delivery specs.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import tarfile
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import yaml

ROOT = Path(__file__).resolve().parent.parent
CH_ROOT = ROOT / "challenges"
SECRET_RE = re.compile(
    r"LTAI[A-Za-z0-9]{12,}|sk-[A-Za-z0-9]{20,}|AKIA[A-Z0-9]{16}|BEGIN (?:RSA |OPENSSH |EC )?PRIVATE KEY"
)


def discover_challenges() -> dict[str, Path]:
    return {
        mp.parent.name: mp.parent
        for mp in sorted(CH_ROOT.rglob("challenge.yaml"), key=lambda p: p.as_posix())
        if mp.is_file()
    }


def get_nested(obj: dict[str, Any], dotted: str, default: Any = None) -> Any:
    cur: Any = obj
    for part in dotted.split("."):
        if isinstance(cur, dict) and part in cur:
            cur = cur[part]
        else:
            return default
    return cur


def resolve_targets(args: argparse.Namespace, repo_map: dict[str, Path]) -> list[str]:
    if args.all:
        return sorted(repo_map.keys())
    selected: list[str] = []
    if args.challenge:
        for tok in args.challenge.split(","):
            t = tok.strip()
            if not t:
                continue
            if t not in repo_map:
                raise SystemExit(f"[convert] unknown challenge: {t}")
            selected.append(t)
    if args.suite:
        want = args.suite.strip().strip("/")
        for cid, cdir in sorted(repo_map.items()):
            rel = cdir.relative_to(CH_ROOT).as_posix()
            if rel.startswith(want + "/"):
                selected.append(cid)
    if args.group:
        gf = ROOT / "groups" / "groups.yaml"
        gdoc = yaml.safe_load(gf.read_text(encoding="utf-8")) if gf.is_file() else {}
        matched = False
        for g in (gdoc or {}).get("groups") or []:
            if g.get("id") == args.group:
                matched = True
                for cid in g.get("challenge_ids") or []:
                    if cid in repo_map:
                        selected.append(cid)
                break
        if not matched:
            raise SystemExit(f"[convert] unknown group: {args.group}")
    return list(dict.fromkeys(selected))


def copy_filtered(src: Path, dst: Path, exclude_names: set[str] | None = None) -> None:
    excl = exclude_names or set()
    for fp in src.rglob("*"):
        rel = fp.relative_to(src)
        if any(part in excl for part in rel.parts) or fp.name in excl:
            continue
        if fp.name in (".env", ".runtime-flags.env", ".supervisor.pid") or ".runtime-flags" in rel.parts:
            continue
        out = dst / rel
        if fp.is_dir():
            out.mkdir(parents=True, exist_ok=True)
        else:
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(fp, out)


def convert_one(
    cid: str,
    src: Path,
    out_root: Path,
    fmt: str,
    custom_profile: dict[str, Any] | None,
) -> dict[str, Any]:
    meta = yaml.safe_load((src / "challenge.yaml").read_text(encoding="utf-8"))
    rel_suite = src.relative_to(CH_ROOT).parent.as_posix()
    warnings: list[str] = []

    if custom_profile:
        layout = str(custom_profile.get("layout") or "flat")
        dst = (out_root / rel_suite / cid) if layout == "preserve_suite" else (out_root / cid)
        dst.mkdir(parents=True, exist_ok=True)
        excl = set(custom_profile.get("exclude_files") or [])
        copy_filtered(src, dst, excl)
        mapping = custom_profile.get("metadata_mapping") or {}
        if mapping:
            mapped: dict[str, Any] = {}
            for out_key, src_expr in mapping.items():
                if isinstance(src_expr, str) and src_expr.startswith("$"):
                    mapped[out_key] = get_nested(meta, src_expr[1:])
                else:
                    mapped[out_key] = src_expr
            extra_tags = list(custom_profile.get("extra_tags") or [])
            if extra_tags and isinstance(mapped.get("tags"), list):
                mapped["tags"] = list(dict.fromkeys(mapped["tags"] + extra_tags))
            meta_name = str(custom_profile.get("metadata_filename") or "delivery-meta.json")
            if meta_name.endswith((".yaml", ".yml")):
                (dst / meta_name).write_text(yaml.safe_dump(mapped, sort_keys=False, allow_unicode=True), encoding="utf-8")
            else:
                (dst / meta_name).write_text(json.dumps(mapped, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    elif fmt == "arena-standard":
        dst = out_root / "challenges" / rel_suite / cid
        copy_filtered(src, dst)
    elif fmt == "ecs-standalone":
        dst = out_root / cid
        copy_filtered(src, dst, exclude_names={"ack-manifest.yaml", "ack-deploy.sh"})
        (dst / "RUN_ECS.md").write_text(
            f"# {cid} — Clean ECS Delivery\n\n```bash\ncd deploy\n./start.sh\n./healthcheck.sh\n./reset.sh\n./stop.sh\n```\n",
            encoding="utf-8",
        )
    elif fmt == "ack-k8s":
        dst = out_root / cid
        copy_filtered(
            src,
            dst,
            exclude_names={"docker-compose.yml", "start.sh", "stop.sh", "reset.sh", "healthcheck.sh", "supervisor.sh", "inject-flags.sh", ".env.example"},
        )
        (dst / "RUN_ACK.md").write_text(
            f"# {cid} — Aliyun ACK Kubernetes Delivery\n\n```bash\n# ClusterIP (auto ACR auth via aliyun-vault):\ncd deploy\n./ack-deploy.sh apply --flag \"FLAG{{your-dynamic-flag}}\" --wait\n\n# Or public SLB with single-host /32 whitelist via aliyun-vault:\n./ack-deploy.sh apply --service-type LoadBalancer --whitelist <your-ip>/32 --wait\n\n./ack-deploy.sh status\n./ack-deploy.sh reset\n./ack-deploy.sh destroy\n```\n",
            encoding="utf-8",
        )
    elif fmt == "ctf-platform":
        dst = out_root / cid
        dst.mkdir(parents=True, exist_ok=True)
        for rel_src, rel_dst in (
            ("docs/briefing.md", "briefing.md"),
            ("docs/writeup.md", "writeup.md"),
            ("deploy/docker-compose.yml", "docker-compose.yml"),
            ("deploy/ack-manifest.yaml", "ack-manifest.yaml"),
            ("images/images.lock.yaml", "images.lock.yaml"),
        ):
            sp = src / rel_src
            if sp.is_file():
                shutil.copy2(sp, dst / rel_dst)
        basic = meta.get("basic") or {}
        sc = meta.get("scoring") or {}
        dep = meta.get("deploy") or {}
        plat_meta = {
            "id": meta["id"],
            "name": basic.get("title") or meta["id"],
            "version": meta.get("version"),
            "version_tags": meta.get("version_tags") or [],
            "suite": rel_suite,
            "category": basic.get("category"),
            "tags": basic.get("tags") or [],
            "difficulty": sc.get("difficulty"),
            "difficulty_weight": sc.get("difficulty_weight"),
            "points": sc.get("total_points"),
            "dynamic_flag": bool(dep.get("dynamic_flag_supported", True)),
            "deployment_modes": dep.get("deployment_modes") or ["ecs-compose", "ack-k8s"],
            "exposed_ports": dep.get("exposed_ports") or [],
            "flags": [
                {"id": f.get("id"), "points": f.get("points"), "weight": f.get("weight"), "mode": f.get("mode")}
                for f in (sc.get("flags") or [])
            ],
        }
        (dst / "challenge.json").write_text(json.dumps(plat_meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    else:
        raise SystemExit(f"[convert] unsupported format: {fmt}")

    # Pre-export secret & 0.0.0.0 hygiene check
    for fp in dst.rglob("*"):
        if fp.is_file() and fp.suffix in (".yaml", ".yml", ".json", ".md", ".sh", ".example"):
            if SECRET_RE.search(fp.read_text(encoding="utf-8", errors="ignore")):
                warnings.append(f"secret-pattern in {cid}/{fp.relative_to(dst)}")
    ports = (meta.get("deploy") or {}).get("exposed_ports") or []
    if not ports or not all(p.get("bind_host") == "0.0.0.0" for p in ports):
        warnings.append(f"{cid}: exposed_ports missing 0.0.0.0 bind_host")

    return {
        "id": cid,
        "suite": rel_suite,
        "version": meta.get("version"),
        "version_tags": meta.get("version_tags") or [],
        "tags": (meta.get("basic") or {}).get("tags") or [],
        "deployment_modes": (meta.get("deploy") or {}).get("deployment_modes") or ["ecs-compose", "ack-k8s"],
        "output_dir": dst.relative_to(out_root).as_posix(),
        "hygiene_warnings": warnings,
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Convert Arena-range unified bundles into target delivery formats")
    ap.add_argument("--challenge", default="", help="Single or comma-separated challenge ID(s)")
    ap.add_argument("--suite", default="", help="Suite folder under challenges/ (e.g. alictf/v3-c19ea551, local/hw-cases, ctf/web)")
    ap.add_argument("--group", default="", help="Group ID from groups/groups.yaml")
    ap.add_argument("--all", action="store_true", help="Convert all challenges in arena-range")
    ap.add_argument(
        "--format",
        default="arena-standard",
        choices=["arena-standard", "ecs-standalone", "ack-k8s", "ctf-platform"],
        help="Built-in output delivery format",
    )
    ap.add_argument("--profile", default="", help="Optional custom YAML conversion profile overriding --format")
    ap.add_argument("--out", required=True, help="Output directory")
    ap.add_argument("--tar", action="store_true", help="Also package output directory as .tar.gz with SHA-256")
    args = ap.parse_args()

    repo_map = discover_challenges()
    cids = resolve_targets(args, repo_map)
    if not cids:
        raise SystemExit("[convert] no challenges matched (pass --challenge, --suite, --group, or --all)")

    custom_profile = None
    if args.profile:
        custom_profile = yaml.safe_load(Path(args.profile).read_text(encoding="utf-8"))
        if not isinstance(custom_profile, dict):
            raise SystemExit(f"[convert] invalid profile YAML: {args.profile}")

    out_root = Path(args.out).resolve()
    if out_root.exists():
        shutil.rmtree(out_root)
    out_root.mkdir(parents=True, exist_ok=True)

    results = []
    all_warnings = []
    for cid in cids:
        rec = convert_one(cid, repo_map[cid], out_root, args.format, custom_profile)
        results.append(rec)
        all_warnings.extend(rec["hygiene_warnings"])

    if not custom_profile and args.format in ("arena-standard", "ack-k8s", "ctf-platform"):
        ack_bundle_src = ROOT / "scripts" / "ack-bundle-deploy.sh"
        if ack_bundle_src.is_file():
            shutil.copy2(ack_bundle_src, out_root / "ack-bundle-deploy.sh")
            (out_root / "ack-bundle-deploy.sh").chmod(0o755)
    if not custom_profile and args.format in ("arena-standard", "ecs-standalone"):
        ecs_bundle_src = ROOT / "scripts" / "ecs-bundle-deploy.sh"
        if ecs_bundle_src.is_file():
            shutil.copy2(ecs_bundle_src, out_root / "ecs-bundle-deploy.sh")
            (out_root / "ecs-bundle-deploy.sh").chmod(0o755)

    manifest = {
        "schema_version": "arena-bundle-export/1",
        "generated_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "format": str(custom_profile.get("name")) if custom_profile else args.format,
        "count": len(results),
        "hygiene_ok": len(all_warnings) == 0,
        "hygiene_warnings": all_warnings,
        "ack_bundle_script": "ack-bundle-deploy.sh" if (out_root / "ack-bundle-deploy.sh").is_file() else "",
        "challenges": results,
    }
    (out_root / "MANIFEST.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    tar_path = ""
    sha256_hex = ""
    if args.tar:
        tar_path = str(out_root) + ".tar.gz"
        with tarfile.open(tar_path, "w:gz") as tf:
            tf.add(out_root, arcname=out_root.name)
        h = hashlib.sha256()
        with open(tar_path, "rb") as fh:
            for chunk in iter(lambda: fh.read(1 << 20), b""):
                h.update(chunk)
        sha256_hex = h.hexdigest()

    print(
        json.dumps(
            {
                "ok": len(all_warnings) == 0,
                "format": manifest["format"],
                "count": len(results),
                "out_dir": str(out_root),
                "tar_gz": tar_path,
                "sha256": sha256_hex,
                "hygiene_warnings": all_warnings[:10],
            },
            indent=2,
            ensure_ascii=False,
        )
    )
    return 0 if not all_warnings else 1


if __name__ == "__main__":
    raise SystemExit(main())
