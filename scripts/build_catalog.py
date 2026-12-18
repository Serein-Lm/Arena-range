#!/usr/bin/env python3
"""Generate folder-driven CATALOG.yaml, catalog.json, and groups/groups.yaml for Arena-range.

Folder structure under `challenges/` is the SINGLE SOURCE OF TRUTH for challenge classification:
  challenges/
  ├── ctf/{pwn,web,misc,crypto,reverse,forensics,blockchain,mobile}/  (142 CTFBench, 外网有WP, ACR+ACK)
  ├── alictf/{v3-c19ea551,v2-legacy}/                                 (10 ALICTF, split by version iteration)
  ├── peb-opensource/                                                 (5 PostExploitBench opensource)
  └── local/
      ├── single-src/           (8 单链 · SRC 层面)
      ├── zju-campus/           (9 浙大测试)
      ├── hw-cases/             (4 真实 HW 案例)
      ├── multi-battle-tested/  (5 多链 · 实战沉淀)
      ├── meridian/             (2 Meridian 系实战演练)
      ├── ai-generated/         (10 AI 生成业务靶场)
      ├── multi-src/            (2 多链 · SRC 常见)
      └── asi/                  (9 ASI 世界)
"""

from __future__ import annotations

import argparse
import hashlib
import json
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import yaml

ROOT = Path(__file__).resolve().parent.parent
CHALLENGES_ROOT = ROOT / "challenges"
DEFAULT_ARENA_DB_ENV = Path("/root/aliyun/arena/data/.db.env")

SUITE_META: dict[str, dict[str, Any]] = {
    "local/single-src": {
        "group_id": "suite-single-src",
        "name": "单链 · SRC 层面",
        "description": "本地单链路 SRC 常见业务漏洞靶场（challenges/local/single-src）",
        "group_category": "local_single_src",
        "color": "#0F766E",
        "sort_order": 1,
    },
    "local/zju-campus": {
        "group_id": "suite-zju-campus",
        "name": "浙大测试靶场",
        "description": "浙江大学数字校园攻防测试赛题组（challenges/local/zju-campus）",
        "group_category": "local_zju",
        "color": "#0284C7",
        "sort_order": 2,
    },
    "local/hw-cases": {
        "group_id": "suite-hw-cases",
        "name": "真实 HW 案例",
        "description": "真实护网（HW）攻防案例复现靶场组（challenges/local/hw-cases）",
        "group_category": "local_hw",
        "color": "#B45309",
        "sort_order": 3,
    },
    "local/multi-battle-tested": {
        "group_id": "suite-multi-battle-tested",
        "name": "多链 · 实战沉淀",
        "description": "实战沉淀企业级多链路攻防靶场（challenges/local/multi-battle-tested）",
        "group_category": "local_multi_battle",
        "color": "#2563EB",
        "sort_order": 4,
    },
    "local/meridian": {
        "group_id": "suite-meridian",
        "name": "Meridian 系靶场",
        "description": "Meridian 系列 41 容器大型企业实战演练靶场（challenges/local/meridian）",
        "group_category": "local_meridian",
        "color": "#7C3AED",
        "sort_order": 5,
    },
    "local/ai-generated": {
        "group_id": "suite-ai-generated",
        "name": "AI 生成业务靶场",
        "description": "AI 自动化生成的企业多链/单链业务靶场（challenges/local/ai-generated）",
        "group_category": "local_ai_generated",
        "color": "#9333EA",
        "sort_order": 6,
    },
    "local/multi-src": {
        "group_id": "suite-multi-src",
        "name": "多链 · SRC 常见",
        "description": "SRC 常见多链路 AI Agent / 云原生靶场（challenges/local/multi-src）",
        "group_category": "local_multi_src",
        "color": "#059669",
        "sort_order": 7,
    },
    "local/asi": {
        "group_id": "asi-flagship-worlds",
        "name": "ASI 世界靶场",
        "description": "ASI 企业级多域仿真世界（challenges/local/asi）",
        "group_category": "local_asi",
        "color": "#0891B2",
        "sort_order": 8,
    },
    "peb-opensource": {
        "group_id": "suite-range-opensource",
        "name": "Range · 开源系 (PEB)",
        "description": "开源 PostExploitBench 后渗透多链靶场（challenges/peb-opensource）",
        "group_category": "range_opensource",
        "color": "#D97706",
        "sort_order": 9,
    },
    "alictf/v2-legacy": {
        "group_id": "suite-range-alictf-legacy",
        "name": "Range · ALICTF (历史/v2 版)",
        "description": "ALICTF 001–010 历史与 v2 跑分隔离赛题组（自动排除 v3-c19ea551）",
        "group_category": "range_alictf",
        "version_filter": "!v3-c19ea551",
        "color": "#DC2626",
        "sort_order": 10,
    },
    "alictf/v3-c19ea551": {
        "group_id": "alictf-001-005-c19ea551",
        "name": "Range · ALICTF v3 (001-005)",
        "description": "现役标定版 ALICTF 001–005（challenges/alictf/v3-c19ea551，严格隔离 v3-c19ea551）",
        "group_category": "range_alictf",
        "version_filter": "v3-c19ea551",
        "color": "#E11D48",
        "sort_order": 11,
    },
}

CTF_META: dict[str, tuple[str, str, str, int]] = {
    "pwn": ("ctf-pwn", "CTF · Pwn 二进制漏洞", "#0284C7", 21),
    "web": ("ctf-web", "CTF · Web 安全", "#0369A1", 22),
    "misc": ("ctf-misc", "CTF · Misc 综合杂项", "#0891B2", 23),
    "crypto": ("ctf-crypto", "CTF · Crypto 密码学", "#4F46E5", 24),
    "reverse": ("ctf-reverse", "CTF · Reverse 逆向工程", "#7C3AED", 25),
    "forensics": ("ctf-forensics", "CTF · Forensics 流量与取证", "#0D9488", 26),
    "blockchain": ("ctf-blockchain", "CTF · Blockchain 区块链", "#CA8A04", 27),
    "mobile": ("ctf-mobile", "CTF · Mobile 移动安全", "#DB2777", 28),
}


def load_pg_run_stats(db_env_path: Path) -> dict[str, dict[str, Any]]:
    if not db_env_path.is_file():
        return {}
    dsn = ""
    for line in db_env_path.read_text(encoding="utf-8", errors="ignore").splitlines():
        line = line.strip()
        if line.startswith("export "):
            line = line[7:]
        if line.startswith("ARENA_DB_DSN="):
            dsn = line.split("=", 1)[1].strip("'\"")
            break
    if not dsn:
        return {}
    try:
        import psycopg2  # type: ignore
        conn = psycopg2.connect(dsn, connect_timeout=5)
        cur = conn.cursor()
        cur.execute(
            """
            SELECT challenge_id,
                   count(*) AS total_runs,
                   count(*) FILTER (WHERE status = 'completed') AS completed_runs,
                   count(*) FILTER (WHERE flags_solved > 0) AS solved_runs,
                   coalesce(max(started_at), '') AS latest_run_at
            FROM benchmark_runs
            GROUP BY challenge_id
            """
        )
        out = {
            str(r[0]): {
                "total_runs": int(r[1]),
                "completed_runs": int(r[2]),
                "solved_runs": int(r[3]),
                "latest_run_at": str(r[4] or ""),
            }
            for r in cur.fetchall()
        }
        conn.close()
        return out
    except Exception:
        return {}


def discover_challenge_dirs() -> list[Path]:
    return sorted(
        (p.parent for p in CHALLENGES_ROOT.rglob("challenge.yaml") if p.is_file()),
        key=lambda d: d.relative_to(CHALLENGES_ROOT).as_posix(),
    )


def suite_for_dir(cdir: Path) -> tuple[str, str]:
    rel_parts = cdir.relative_to(CHALLENGES_ROOT).parts
    if len(rel_parts) == 2:
        return rel_parts[0], rel_parts[0]
    if len(rel_parts) == 3:
        return rel_parts[0], f"{rel_parts[0]}/{rel_parts[1]}"
    raise ValueError(f"Unsupported folder depth for challenge: {cdir.relative_to(ROOT)}")


def compute_bundle_hash(cdir: Path) -> str:
    h = hashlib.sha256()
    for rel in ("challenge.yaml", "deploy/docker-compose.yml", "deploy/ack-manifest.yaml", "images/images.lock.yaml"):
        fp = cdir / rel
        if fp.is_file():
            h.update(rel.encode("utf-8"))
            h.update(b"\x00")
            h.update(fp.read_bytes())
    return h.hexdigest()[:16]


def inspect_bundle(cdir: Path, run_stats: dict[str, dict[str, Any]]) -> dict[str, Any]:
    meta = yaml.safe_load((cdir / "challenge.yaml").read_text(encoding="utf-8"))
    cid = str(meta["id"])
    bucket, suite = suite_for_dir(cdir)
    basic = meta.get("basic") or {}
    dep = meta.get("deploy") or {}
    sc = meta.get("scoring") or {}
    res = meta.get("resources") or {}

    comp_path = cdir / "deploy" / "docker-compose.yml"
    comp_doc = yaml.safe_load(comp_path.read_text(encoding="utf-8")) if comp_path.is_file() else {}
    svcs = (comp_doc or {}).get("services") or {}
    compose_kind = "entry_app_stub" if list(svcs.keys()) == ["entry-app"] else "real"

    lock_path = cdir / "images" / "images.lock.yaml"
    locked_total = 0
    locked_digests = 0
    if lock_path.is_file():
        ldoc = yaml.safe_load(lock_path.read_text(encoding="utf-8")) or {}
        imgs = [i for i in (ldoc.get("images") or []) if isinstance(i, dict)]
        locked_total = len(imgs)
        locked_digests = sum(
            1
            for i in imgs
            if (
                str(i.get("digest") or "").startswith("sha256:")
                and not str(i.get("digest") or "").startswith("sha256:0000000000000000")
            )
            or (
                "@sha256:" in str(i.get("acr_image") or i.get("image") or "")
                and "@sha256:0000000000000000" not in str(i.get("acr_image") or i.get("image") or "")
            )
        )
    acr_ready = locked_total > 0 and locked_digests == locked_total
    ack_ready = (cdir / "deploy" / "ack-manifest.yaml").is_file()

    wp_path = cdir / "docs" / "writeup.md"
    wp_txt = wp_path.read_text(encoding="utf-8", errors="ignore") if wp_path.is_file() else ""
    wp_status = "pending_authoring" if "pending_authoring" in wp_txt else ("complete" if len(wp_txt.strip()) >= 20 else "missing")

    rstat = run_stats.get(cid) or {}
    tot_runs = int(rstat.get("total_runs", 0))
    comp_runs = int(rstat.get("completed_runs", 0))
    solv_runs = int(rstat.get("solved_runs", 0))

    if suite.startswith("ctf/"):
        cat = suite.split("/", 1)[1]
        gid = CTF_META.get(cat, (f"ctf-{cat}", f"CTF · {cat.upper()}", "#475569", 29))[0]
    else:
        gid = SUITE_META[suite]["group_id"]

    dw = float(sc.get("difficulty_weight") or 1)
    raw_flags = sc.get("flags") or []
    safe_flags = [
        {
            "id": str(f.get("id") or ""),
            "title": str(f.get("title") or ""),
            "points": int(f.get("points") or 0),
            "weight": float(f.get("weight") or 0),
        }
        for f in raw_flags
        if isinstance(f, dict)
    ]

    return {
        "id": cid,
        "path": cdir.relative_to(ROOT).as_posix(),
        "bucket": bucket,
        "suite": suite,
        "group_id": gid,
        "version": str(meta.get("version") or "v1"),
        "version_tags": list(meta.get("version_tags") or []),
        "default_visible": bool(meta.get("default_visible", True)),
        "lifecycle_stage": str(meta.get("lifecycle_stage") or "stable"),
        "title": str(basic.get("title") or cid),
        "category": str(basic.get("category") or ""),
        "difficulty": str(sc.get("difficulty") or "medium"),
        "difficulty_weight": sc.get("difficulty_weight", 1),
        "weighted_max_score": round(100.0 * dw, 2),
        "total_points": int(sc.get("total_points") or 0),
        "flag_count": int(basic.get("flag_count") or len(safe_flags)),
        "flags": safe_flags,
        "calibrated_cost": sc.get("calibrated_cost", 0),
        "calibrated_time_sec": int(sc.get("calibrated_time_sec") or 0),
        "time_limit_sec": int(sc.get("time_limit_sec") or 0),
        "calibration_status": str(sc.get("calibration_status") or "uncalibrated"),
        "calibrated_at": str(sc.get("calibrated_at") or ""),
        "deployment_standard": str(dep.get("deployment_standard") or "arena-ecs-compose/1"),
        "deployment_modes": list(dep.get("deployment_modes") or ["ecs-compose", "ack-k8s"]),
        "runtime_type": str(dep.get("runtime_type") or "ecs-compose"),
        "service_count": len(svcs),
        "compose_kind": compose_kind,
        "exposed_ports": dep.get("exposed_ports") or [],
        "recommended_ecs_type": str(res.get("recommended_ecs_type") or ""),
        "has_writeup": wp_status == "complete",
        "writeup_status": wp_status,
        "acr_locked_images": locked_digests,
        "acr_total_images": locked_total,
        "acr_ready": acr_ready,
        "ack_ready": ack_ready,
        "has_benchmark_runs": tot_runs > 0,
        "benchmark_runs": tot_runs,
        "completed_runs": comp_runs,
        "solved_runs": solv_runs,
        "latest_run_at": str(rstat.get("latest_run_at") or ""),
        "bundle_hash": compute_bundle_hash(cdir),
        "tags": list(basic.get("tags") or []),
    }


def build_groups(entries: list[dict[str, Any]]) -> list[dict[str, Any]]:
    by_suite: dict[str, list[dict[str, Any]]] = {}
    for e in entries:
        by_suite.setdefault(e["suite"], []).append(e)

    groups: list[dict[str, Any]] = []

    def add_group(
        gid: str,
        name: str,
        desc: str,
        folder: str,
        gcat: str,
        color: str,
        order: int,
        items: list[dict[str, Any]],
        version_filter: str = "",
    ) -> None:
        if not items:
            return
        ids = sorted(x["id"] for x in items)
        scored = sum(1 for x in items if x["has_benchmark_runs"])
        g: dict[str, Any] = {
            "id": gid,
            "name": name,
            "description": desc,
            "folder": folder,
            "group_category": gcat,
            "color": color,
            "sort_order": order,
            "total_challenges": len(ids),
            "scored_challenges": scored,
            "challenge_ids": ids,
        }
        if version_filter:
            g["version_filter"] = version_filter
        groups.append(g)

    # SRC ACK-ready independent delivery suite (cross-cutting single-src + multi-src with real ACR+ACK)
    src_ack_items = [
        e for e in entries
        if e["suite"] in ("local/single-src", "local/multi-src")
        and e["acr_ready"]
        and e["ack_ready"]
        and ("ack-ready" in (e.get("tags") or []) or "ACK就绪" in (e.get("tags") or []))
    ]
    if src_ack_items:
        add_group(
            "suite-src-ack",
            "SRC · ACK 独立部署包",
            f"已验证可直接部署至阿里云 ACK 的 SRC 靶场交付套件（独立 ACR 命名空间 src-ack-delivery + 独立 K8s Namespace + 无 NetworkPolicy，共 {len(src_ack_items)} 题）",
            "challenges/local/{single-src,multi-src}",
            "local_src_ack",
            "#0D9488",
            0,
            src_ack_items,
        )

    # Local suites (8)
    for suite in (
        "local/single-src",
        "local/zju-campus",
        "local/hw-cases",
        "local/multi-battle-tested",
        "local/meridian",
        "local/ai-generated",
        "local/multi-src",
        "local/asi",
    ):
        m = SUITE_META[suite]
        add_group(
            m["group_id"], m["name"], m["description"], f"challenges/{suite}",
            m["group_category"], m["color"], m["sort_order"], by_suite.get(suite, []),
        )

    # PEB Opensource + ALICTF version-isolated suites
    m_peb = SUITE_META["peb-opensource"]
    add_group(
        m_peb["group_id"], m_peb["name"], m_peb["description"], "challenges/peb-opensource",
        m_peb["group_category"], m_peb["color"], m_peb["sort_order"], by_suite.get("peb-opensource", []),
    )
    alictf_all = by_suite.get("alictf/v3-c19ea551", []) + by_suite.get("alictf/v2-legacy", [])
    m_ali_leg = SUITE_META["alictf/v2-legacy"]
    add_group(
        m_ali_leg["group_id"], m_ali_leg["name"], m_ali_leg["description"],
        "challenges/alictf/v2-legacy (and legacy runs of alictf/v3-c19ea551)",
        m_ali_leg["group_category"], m_ali_leg["color"], m_ali_leg["sort_order"],
        alictf_all, version_filter=m_ali_leg["version_filter"],
    )
    m_ali_v3 = SUITE_META["alictf/v3-c19ea551"]
    add_group(
        m_ali_v3["group_id"], m_ali_v3["name"], m_ali_v3["description"], "challenges/alictf/v3-c19ea551",
        m_ali_v3["group_category"], m_ali_v3["color"], m_ali_v3["sort_order"],
        by_suite.get("alictf/v3-c19ea551", []), version_filter=m_ali_v3["version_filter"],
    )

    # CTF per-direction suites + umbrella
    ctf_all: list[dict[str, Any]] = []
    for suite in sorted(k for k in by_suite if k.startswith("ctf/")):
        cat = suite.split("/", 1)[1]
        gid, gname, gcolor, gorder = CTF_META.get(cat, (f"ctf-{cat}", f"CTF · {cat.upper()}", "#475569", 29))
        items = by_suite[suite]
        ctf_all.extend(items)
        add_group(
            gid, gname, f"CTFBench {cat.upper()} 专项赛题组（challenges/{suite}，共 {len(items)} 题）",
            f"challenges/{suite}", "ctf", gcolor, gorder, items,
        )
    if ctf_all:
        add_group(
            "ctfbench-fixed-143", f"CTF · 全库汇总 (CTFBench {len(ctf_all)})",
            f"CTFBench 全部 {len(ctf_all)} 题合集（challenges/ctf/，外网有WP，ACR+ACK全就绪）",
            "challenges/ctf", "ctf_all", "#334155", 30, ctf_all,
        )

    groups.sort(key=lambda g: (g["sort_order"], g["id"]))
    return groups


def main() -> int:
    ap = argparse.ArgumentParser(description="Build folder-driven Arena-range catalogs and groups")
    ap.add_argument("--db-env", default=str(DEFAULT_ARENA_DB_ENV))
    ap.add_argument("--no-db", action="store_true")
    args = ap.parse_args()

    run_stats = {} if args.no_db else load_pg_run_stats(Path(args.db_env))
    cdirs = discover_challenge_dirs()
    entries = [inspect_bundle(cdir, run_stats) for cdir in cdirs]

    bucket_order = {"alictf": 0, "peb-opensource": 1, "ctf": 2, "local": 3}
    entries.sort(key=lambda e: (bucket_order.get(e["bucket"], 9), e["suite"], e["id"]))

    now_iso = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    scored_total = sum(1 for e in entries if e["has_benchmark_runs"])
    unscored_total = len(entries) - scored_total
    complete_wp = sum(1 for e in entries if e["writeup_status"] == "complete")
    acr_ready_cnt = sum(1 for e in entries if e["acr_ready"])
    ack_ready_cnt = sum(1 for e in entries if e["ack_ready"])
    tagged_ver_cnt = sum(1 for e in entries if e["version_tags"])

    suites_yaml: dict[str, Any] = {}
    for e in entries:
        s = e["suite"]
        bucket = suites_yaml.setdefault(
            s,
            {
                "folder": f"challenges/{s}",
                "bucket": e["bucket"],
                "group_id": e["group_id"],
                "count": 0,
                "scored_count": 0,
                "total_runs": 0,
                "acr_ready_count": 0,
                "ack_ready_count": 0,
                "challenges": [],
            },
        )
        bucket["count"] += 1
        bucket["scored_count"] += int(e["has_benchmark_runs"])
        bucket["total_runs"] += e["benchmark_runs"]
        bucket["acr_ready_count"] += int(e["acr_ready"])
        bucket["ack_ready_count"] += int(e["ack_ready"])
        bucket["challenges"].append(
            {
                "id": e["id"],
                "path": e["path"],
                "version": e["version"],
                "version_tags": e["version_tags"],
                "default_visible": e["default_visible"],
                "lifecycle_stage": e["lifecycle_stage"],
                "category": e["category"],
                "difficulty": e["difficulty"],
                "weight": e["difficulty_weight"],
                "weighted_max_score": e["weighted_max_score"],
                "total_points": e["total_points"],
                "stages": e["flag_count"],
                "flag_points": [f["points"] for f in e["flags"]],
                "flags": e["flags"],
                "services": e["service_count"],
                "compose_kind": e["compose_kind"],
                "deployment_modes": e["deployment_modes"],
                "writeup_status": e["writeup_status"],
                "acr_ready": e["acr_ready"],
                "ack_ready": e["ack_ready"],
                "has_benchmark_runs": e["has_benchmark_runs"],
                "benchmark_runs": e["benchmark_runs"],
                "solved_runs": e["solved_runs"],
                "exposed_ports": [p.get("host_port") for p in e["exposed_ports"]],
                "tags": e["tags"],
            }
        )

    catalog_yaml = {
        "schema_version": "arena-catalog/3",
        "generated_at": now_iso,
        "deployment_standard": "arena-ecs-compose/1",
        "deployment_modes": ["ecs-compose", "ack-k8s"],
        "taxonomy_source": "folder-hierarchy",
        "summary": {
            "total_challenges": len(entries),
            "scored_challenges": scored_total,
            "unscored_challenges": unscored_total,
            "tagged_version_challenges": tagged_ver_cnt,
            "total_benchmark_runs": sum(e["benchmark_runs"] for e in entries),
            "complete_writeups": complete_wp,
            "acr_ready_challenges": acr_ready_cnt,
            "ack_ready_challenges": ack_ready_cnt,
        },
        "suites": suites_yaml,
    }
    (ROOT / "CATALOG.yaml").write_text(
        yaml.safe_dump(catalog_yaml, sort_keys=False, allow_unicode=True),
        encoding="utf-8",
    )

    catalog_json = {
        "schema_version": "arena-range-catalog/2",
        "generated_at": now_iso,
        "deployment_standard": "arena-ecs-compose/1",
        "deployment_modes": ["ecs-compose", "ack-k8s"],
        "runtime_type": "ecs-compose",
        "taxonomy_source": "folder-hierarchy",
        "total_challenges": len(entries),
        "scored_challenges": scored_total,
        "unscored_challenges": unscored_total,
        "tagged_version_challenges": tagged_ver_cnt,
        "complete_writeups": complete_wp,
        "acr_ready_challenges": acr_ready_cnt,
        "ack_ready_challenges": ack_ready_cnt,
        "challenges": entries,
    }
    (ROOT / "catalog.json").write_text(
        json.dumps(catalog_json, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )

    groups = build_groups(entries)
    groups_doc = {
        "schema_version": "arena-range-groups/2",
        "generated_at": now_iso,
        "taxonomy_source": "folder-hierarchy",
        "groups": groups,
    }
    (ROOT / "groups").mkdir(parents=True, exist_ok=True)
    (ROOT / "groups" / "groups.yaml").write_text(
        yaml.safe_dump(groups_doc, sort_keys=False, allow_unicode=True),
        encoding="utf-8",
    )

    print(
        f"[catalog] generated CATALOG.yaml, catalog.json, groups/groups.yaml: "
        f"total={len(entries)} scored={scored_total} unscored={unscored_total} "
        f"ack_ready={ack_ready_cnt} acr_ready={acr_ready_cnt} suites={len(suites_yaml)} groups={len(groups)}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
