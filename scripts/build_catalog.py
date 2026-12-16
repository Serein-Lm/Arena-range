#!/usr/bin/env python3
"""
Generate standardized CATALOG.yaml index in /root/aliyun/arena-range grouping all challenges
by domain family with version, difficulty, stage count, exposed ports, tags, and ACR standard.
"""
from pathlib import Path
import yaml

ROOT = Path(__file__).resolve().parent.parent


def classify_family(cid: str, tags: list[str], category: str) -> str:
    if cid.startswith("range-ali-ctf-"):
        return "alictf-postexploit"
    if cid.startswith("campus-"):
        return "campus-enterprise"
    if cid.startswith("asi-"):
        return "asi-enterprise-sim"
    if cid.startswith("se-") or "社工" in tags:
        return "social-engineering"
    if any(k in cid for k in ("cloud", "kube", "csi", "agent", "model", "skill", "render")):
        return "cloud-native-and-ai"
    return "enterprise-redteam"


def main():
    cdirs = sorted(p for p in (ROOT / "challenges").iterdir() if p.is_dir())
    families: dict[str, list[dict]] = {}
    for cdir in cdirs:
        mp = cdir / "challenge.yaml"
        if not mp.exists():
            continue
        meta = yaml.safe_load(mp.read_text(encoding="utf-8"))
        cid = meta["id"]
        basic = meta.get("basic", {})
        dep = meta.get("deploy", {})
        sc = meta.get("scoring", {})
        fam = classify_family(cid, basic.get("tags") or [], basic.get("category") or "")
        families.setdefault(fam, []).append({
            "id": cid,
            "path": f"challenges/{cid}",
            "version": meta.get("version", "v1"),
            "difficulty": sc.get("difficulty", "medium"),
            "stages": basic.get("flag_count", len(sc.get("flags") or [])),
            "total_points": sc.get("total_points", 0),
            "time_limit_sec": sc.get("time_limit_sec", 0),
            "exposed_ports": [p.get("host_port") for p in (dep.get("exposed_ports") or [])],
            "tags": basic.get("tags") or [],
            "standard": dep.get("deployment_standard", "arena-ecs-compose/1"),
        })
    catalog = {
        "schema_version": "arena-range-catalog/1",
        "deployment_standard": "arena-ecs-compose/1",
        "total_challenges": sum(len(v) for v in families.values()),
        "families": {k: {"count": len(v), "challenges": v} for k, v in sorted(families.items())},
    }
    out = ROOT / "CATALOG.yaml"
    out.write_text(yaml.safe_dump(catalog, sort_keys=False, allow_unicode=True), encoding="utf-8")
    print(f"[catalog] generated {out} with {catalog['total_challenges']} challenges across {len(families)} families")


if __name__ == "__main__":
    main()
