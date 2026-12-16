#!/usr/bin/env bash
# Unified Aliyun ECS Docker Compose Range Runner (zero platform dependencies).
#
# Usage:
#   ./scripts/ecs-range.sh list
#   ./scripts/ecs-range.sh info <challenge_id>
#   ./scripts/ecs-range.sh start <challenge_id> [--acr <registry/ns>] [--seed <seed>]
#   ./scripts/ecs-range.sh healthcheck <challenge_id>
#   ./scripts/ecs-range.sh stop <challenge_id>
#   ./scripts/ecs-range.sh validate [--docker-check]
set +x
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CMD="${1:-help}"
shift || true

usage() {
  cat <<'EOF'
Arena-range Unified ECS Runner (arena-ecs-compose/1)

Commands:
  list                                 List all standardized ECS challenges and exposed ports
  info <challenge_id>                  Show metadata, exposed ports, ACR images, and required flags
  start <challenge_id> [--acr <pfx>] [--seed <seed>]
                                       Generate dynamic flags, start ECS Docker Compose, and verify health
  healthcheck <challenge_id>           Verify 0.0.0.0 ports, running containers, and outbound block
  stop <challenge_id>                  Stop containers, stop supervisor, and clean runtime flags
  validate [--docker-check]            Validate all delivery bundles against arena-ecs-compose/1
EOF
}

require_challenge() {
  local cid="${1:-}"
  [[ -n "$cid" ]] || { echo "[error] challenge_id is required" >&2; usage >&2; exit 2; }
  local cdir="$ROOT_DIR/challenges/$cid"
  [[ -f "$cdir/challenge.yaml" ]] || { echo "[error] unknown challenge: $cid" >&2; exit 1; }
  printf '%s' "$cdir"
}

case "$CMD" in
  list)
    python3 - "$ROOT_DIR/catalog.json" <<'PY'
import json, sys
cat = json.load(open(sys.argv[1], encoding="utf-8"))
print(f"{'ID':28s} {'DIFF':8s} {'FLAGS':5s} {'SVCS':4s} {'WP':8s} {'EXPOSED PORTS (0.0.0.0)'}")
print("-" * 92)
for c in cat["challenges"]:
    ports = ", ".join(f"{p['service']}:{p['host_port']}/{p['protocol']}" for p in c["exposed_ports"][:4])
    if len(c["exposed_ports"]) > 4:
        ports += f" (+{len(c['exposed_ports']) - 4})"
    wp = "full" if c.get("writeup_status") == "complete" else "template"
    print(f"{c['id']:28s} {c['difficulty']:8s} {c['flag_count']:<5d} {c['service_count']:<4d} {wp:8s} {ports}")
print(f"\nTotal: {cat['total_challenges']} challenges | Standard: {cat['deployment_standard']}")
PY
    ;;

  info)
    CDIR="$(require_challenge "${1:-}")"
    python3 - "$CDIR/challenge.yaml" <<'PY'
import json, sys, yaml
m = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))
print(json.dumps({
    "id": m["id"],
    "version": m.get("version"),
    "title": m["basic"]["title"],
    "difficulty": m["scoring"]["difficulty"],
    "total_points": m["scoring"]["total_points"],
    "deployment_standard": m["deploy"]["deployment_standard"],
    "runtime_type": m["deploy"]["runtime_type"],
    "recommended_ecs_type": m["resources"].get("recommended_ecs_type"),
    "exposed_ports": m["deploy"]["exposed_ports"],
    "flags": [{"id": f["id"], "points": f["points"], "weight": f["weight"]} for f in m["scoring"]["flags"]],
    "acr_images": m.get("acr", {}).get("images", []),
    "docs": {"briefing": m["basic"]["briefing_file"], "writeup": m["basic"]["writeup_file"]},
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
    # Populate any missing ARENA_FLAG_* variables dynamically
    eval "$(python3 - "$CDIR/challenge.yaml" "$SEED" <<'PY'
import hashlib, os, re, secrets, shlex, sys, yaml
m = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))
seed = sys.argv[2]
for idx, f in enumerate(m["scoring"]["flags"]):
    slug = re.sub(r"[^A-Za-z0-9]+", "_", f["id"].upper()).strip("_") or f"STAGE_{idx+1}"
    var = f"ARENA_FLAG_{slug}"
    if os.environ.get(var):
        continue
    if seed:
        tok = hashlib.sha256(f"{seed}:{m['id']}:{f['id']}".encode()).hexdigest()[:24]
    else:
        tok = secrets.token_hex(12)
    print(f"export {var}={shlex.quote('FLAG{' + tok + '}')}")
PY
)"
    exec "$CDIR/deploy/start.sh"
    ;;

  healthcheck)
    CDIR="$(require_challenge "${1:-}")"
    exec "$CDIR/deploy/healthcheck.sh"
    ;;

  stop)
    CDIR="$(require_challenge "${1:-}")"
    exec "$CDIR/deploy/stop.sh"
    ;;

  validate)
    exec python3 "$ROOT_DIR/scripts/validate.py" "$@"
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
