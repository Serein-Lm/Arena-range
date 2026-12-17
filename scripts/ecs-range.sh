#!/usr/bin/env bash
# Unified Arena-range Dual-Mode (ECS + ACK) Runner & Delivery Converter CLI.
# Folder hierarchy under challenges/ is the single source of truth for suite classification.
set +x
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CMD="${1:-help}"
shift || true

usage() {
  cat <<'EOF'
Arena-range Dual-Mode Runner & Converter (ECS Compose + Aliyun ACK)

Commands:
  list [--bucket B] [--suite S] [--version-tag T] [--scored|--unscored] [--all-versions]
                                       List tagged challenges (defaults to tagged/default-visible versions)
  info <challenge_id>                  Show metadata, folder path, version tags, ports, ACR/ACK status, and runs
  start <challenge_id> [--acr <pfx>] [--seed <seed>]
                                       Generate dynamic flags, start clean-ECS Compose, and verify health
  reset <challenge_id> [--seed <seed>] Stop, rotate fresh dynamic flags, restart, and verify health
  healthcheck <challenge_id>           Verify exact container count, 0.0.0.0 bind, host route/iptables, and ports
  stop <challenge_id>                  Stop containers, stop supervisor, and clean runtime flags
  ack <render|apply|reset|status|destroy> <challenge_id>
                                       Run Aliyun ACK Kubernetes workflow for any challenge
  export [convert_bundle.py flags]     Convert & export bundles (--format arena-standard|ecs-standalone|ack-k8s|ctf-platform or --profile)
  validate [--docker-check]            Validate all bundles, dual-mode scripts, ACK YAML, and folder taxonomy
  catalog [--no-db]                    Regenerate CATALOG.yaml, catalog.json, and groups/groups.yaml from folders
EOF
}

require_challenge() {
  local cid="${1:-}"
  [[ -n "$cid" ]] || { echo "[error] challenge_id is required" >&2; usage >&2; exit 2; }
  python3 - "$ROOT_DIR" "$cid" <<'PY'
import sys
from pathlib import Path

root = Path(sys.argv[1])
q = sys.argv[2].strip().strip("/")
ch_root = root / "challenges"

for cand in (root / q, ch_root / q):
    if (cand / "challenge.yaml").is_file():
        print(str(cand.resolve()))
        sys.exit(0)

matches = sorted(p.parent.resolve() for p in ch_root.rglob("challenge.yaml") if p.parent.name == q)
if len(matches) == 1:
    print(str(matches[0]))
    sys.exit(0)
if len(matches) > 1:
    sys.stderr.write(f"[error] ambiguous challenge_id {q!r}: {[str(m.relative_to(root)) for m in matches]}\n")
    sys.exit(1)
sys.stderr.write(f"[error] unknown challenge: {q}\n")
sys.exit(1)
PY
}

case "$CMD" in
  list)
    python3 - "$ROOT_DIR/catalog.json" "$@" <<'PY'
import argparse, json, sys

cat = json.load(open(sys.argv[1], encoding="utf-8"))
ap = argparse.ArgumentParser(prog="ecs-range.sh list")
ap.add_argument("--bucket", default="", help="Filter by top folder (alictf|peb-opensource|ctf|local)")
ap.add_argument("--suite", default="", help="Filter by suite folder (e.g. alictf/v3-c19ea551, local/hw-cases, ctf/web)")
ap.add_argument("--version-tag", default="", help="Filter by version_tags entry")
ap.add_argument("--scored", action="store_true", help="Only challenges with benchmark runs")
ap.add_argument("--unscored", action="store_true", help="Only challenges without benchmark runs")
ap.add_argument("--all-versions", action="store_true", help="Include untagged/non-default versions")
args = ap.parse_args(sys.argv[2:])

items = cat.get("challenges") or []
if not args.all_versions:
    items = [c for c in items if (c.get("version_tags") and c.get("default_visible", True))]
if args.bucket:
    items = [c for c in items if c.get("bucket") == args.bucket]
if args.suite:
    items = [c for c in items if c.get("suite") == args.suite]
if args.version_tag:
    vt = args.version_tag.strip().lower()
    items = [c for c in items if any(vt in str(t).lower() for t in (c.get("version_tags") or []))]
if args.scored:
    items = [c for c in items if c.get("has_benchmark_runs")]
if args.unscored:
    items = [c for c in items if not c.get("has_benchmark_runs")]

print(f"{'SUITE':24s} {'ID':32s} {'RUNS':4s} {'ACR':3s} {'ACK':3s} {'VERSION TAGS':32s} {'PORTS (0.0.0.0)'}")
print("-" * 124)
for c in items:
    ports = ", ".join(f"{p['service']}:{p['host_port']}/{p['protocol']}" for p in (c.get("exposed_ports") or [])[:2])
    if len(c.get("exposed_ports") or []) > 2:
        ports += f" (+{len(c['exposed_ports']) - 2})"
    acr = "YES" if c.get("acr_ready") else "-"
    ack = "YES" if c.get("ack_ready") else "-"
    vtags = ",".join(c.get("version_tags") or [])[:32]
    print(f"{c.get('suite',''):24s} {c['id'][:32]:32s} {int(c.get('benchmark_runs',0)):4d} {acr:3s} {ack:3s} {vtags:32s} {ports}")

scored = sum(1 for c in items if c.get("has_benchmark_runs"))
print(
    f"\nShown: {len(items)} tagged challenges (scored={scored}, unscored={len(items)-scored}) "
    f"| Repo Total: {cat['total_challenges']} | Modes: ECS Compose + Aliyun ACK"
)
PY
    ;;

  info)
    CDIR="$(require_challenge "${1:-}")"
    python3 - "$ROOT_DIR" "$CDIR" <<'PY'
import json, sys, yaml
from pathlib import Path

root = Path(sys.argv[1])
cdir = Path(sys.argv[2])
m = yaml.safe_load((cdir / "challenge.yaml").read_text(encoding="utf-8"))
rel = cdir.relative_to(root).as_posix()
parts = cdir.relative_to(root / "challenges").parts
bucket = parts[0]
suite = parts[0] if len(parts) == 2 else f"{parts[0]}/{parts[1]}"
runs_info = {}
cj = root / "catalog.json"
if cj.is_file():
    for it in json.loads(cj.read_text(encoding="utf-8")).get("challenges") or []:
        if it.get("id") == m["id"]:
            runs_info = {
                "has_benchmark_runs": it.get("has_benchmark_runs", False),
                "benchmark_runs": it.get("benchmark_runs", 0),
                "solved_runs": it.get("solved_runs", 0),
                "compose_kind": it.get("compose_kind"),
                "acr_ready": it.get("acr_ready"),
                "ack_ready": it.get("ack_ready"),
            }
            break
print(json.dumps({
    "id": m["id"],
    "path": rel,
    "bucket": bucket,
    "suite": suite,
    "version": m.get("version"),
    "version_tags": m.get("version_tags") or [],
    "default_visible": m.get("default_visible", True),
    "lifecycle_stage": m.get("lifecycle_stage", "stable"),
    "title": m["basic"]["title"],
    "tags": m["basic"].get("tags") or [],
    "difficulty": m["scoring"]["difficulty"],
    "total_points": m["scoring"]["total_points"],
    "deployment_modes": m["deploy"].get("deployment_modes") or ["ecs-compose", "ack-k8s"],
    "recommended_ecs_type": m["resources"].get("recommended_ecs_type"),
    "exposed_ports": m["deploy"]["exposed_ports"],
    "flags": [{"id": f["id"], "points": f["points"], "weight": f["weight"]} for f in m["scoring"]["flags"]],
    "docs": {"briefing": m["basic"]["briefing_file"], "writeup": m.get("writeup_file") or m["basic"].get("writeup_file")},
    **runs_info,
}, indent=2, ensure_ascii=False))
PY
    ;;

  start)
    CID="${1:-}"
    shift || true
    CDIR="$(require_challenge "$CID")"
    ACR_OVERRIDE=""
    SEED=""
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --acr) ACR_OVERRIDE="$2"; shift 2 ;;
        --seed) SEED="$2"; shift 2 ;;
        *) echo "[error] unknown option: $1" >&2; exit 2 ;;
      esac
    done
    [[ -n "$ACR_OVERRIDE" ]] && export ARENA_ACR_PREFIX="$ACR_OVERRIDE"
    if [[ -n "$SEED" ]]; then
      "$CDIR/deploy/inject-flags.sh" --seed "$SEED"
    fi
    exec "$CDIR/deploy/start.sh"
    ;;

  reset)
    CID="${1:-}"
    shift || true
    CDIR="$(require_challenge "$CID")"
    exec "$CDIR/deploy/reset.sh" "$@"
    ;;

  healthcheck)
    CDIR="$(require_challenge "${1:-}")"
    exec "$CDIR/deploy/healthcheck.sh"
    ;;

  stop)
    CDIR="$(require_challenge "${1:-}")"
    exec "$CDIR/deploy/stop.sh"
    ;;

  ack)
    SUB="${1:-}"
    CID="${2:-}"
    [[ -n "$SUB" && -n "$CID" ]] || { echo "Usage: $0 ack <render|apply|reset|status|destroy> <challenge_id>" >&2; exit 2; }
    CDIR="$(require_challenge "$CID")"
    exec "$CDIR/deploy/ack-deploy.sh" "$SUB"
    ;;

  export)
    exec python3 "$ROOT_DIR/scripts/convert_bundle.py" "$@"
    ;;

  validate)
    exec python3 "$ROOT_DIR/scripts/validate.py" "$@"
    ;;

  catalog)
    exec python3 "$ROOT_DIR/scripts/build_catalog.py" "$@"
    ;;

  -h|--help|help)
    usage
    ;;

  *)
    echo "[error] unknown command: $CMD" >&2
    usage >&2
    exit 2
    ;;
esac
