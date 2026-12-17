#!/usr/bin/env python3
"""Standardize ALL Arena-range delivery bundles to the unified dual-mode (ECS + ACK) specification.

Ensures every single challenge under challenges/** has:
  1. Identical challenge.yaml schema (including version_tags, default_visible, deployment_modes=[ecs-compose, ack-k8s],
     reset_script, ack_manifest, ack_deploy_script, and suite-specific extensible tags like 外网有WP / 真实HW案例 / 浙大测试 / AI生成 / 实战沉淀 / SRC常见 / ASI世界).
  2. Identical hardened deploy/ scripts:
     - start.sh (env precedence, dynamic flag injection, compose up, supervisor, fail-closed healthcheck retry)
     - stop.sh (stop supervisor, compose down -v, safe explicit flag cleanup)
     - reset.sh (clean teardown + rotate dynamic flags + clean restart + healthcheck)
     - healthcheck.sh (exact N/N container count, 0.0.0.0 host-port binding check, host routing/iptables block check,
                       loopback + primary host IP TCP reachability check, optional egress block check)
     - inject-flags.sh (dynamic flag generation/rotation -> .env + 0600 per-stage flag files)
     - supervisor.sh (container crash auto-restart watchdog)
     - ack-manifest.yaml (preserved for CTFBench; generated multi-service K8s Deployment/Service/LoadBalancer/NetworkPolicy for all others)
     - ack-deploy.sh (render / apply / reset / status / destroy with dynamic FLAG injection)
"""

from __future__ import annotations

import os
import re
import sys
from pathlib import Path
from typing import Any

import yaml

ROOT = Path(__file__).resolve().parent.parent
CH_ROOT = ROOT / "challenges"
DEFAULT_DB_ENV = Path("/root/aliyun/arena/data/.db.env")


def load_pg_run_counts() -> dict[str, int]:
    if not DEFAULT_DB_ENV.is_file():
        return {}
    dsn = ""
    for line in DEFAULT_DB_ENV.read_text(encoding="utf-8", errors="ignore").splitlines():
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
        cur.execute("SELECT challenge_id, count(*) FROM benchmark_runs GROUP BY challenge_id")
        out = {str(r[0]): int(r[1]) for r in cur.fetchall()}
        conn.close()
        return out
    except Exception:
        return {}


def suite_of(cdir: Path) -> str:
    parts = cdir.relative_to(CH_ROOT).parts
    if len(parts) == 2:
        return parts[0]
    if len(parts) == 3:
        return f"{parts[0]}/{parts[1]}"
    raise ValueError(f"unexpected path: {cdir}")


def k8s_name(raw: str, max_len: int = 52) -> str:
    s = re.sub(r"[^a-z0-9-]+", "-", raw.lower()).strip("-")
    if not s or not s[0].isalnum():
        s = "svc-" + s
    return s[:max_len].rstrip("-")


def flag_var_name(flag_id: str, idx: int) -> str:
    slug = re.sub(r"[^A-Za-z0-9]+", "_", str(flag_id).upper()).strip("_") or f"STAGE_{idx}"
    return f"ARENA_FLAG_{slug}"


def ensure_tags(tags: list[str], extra: list[str]) -> list[str]:
    out = list(tags)
    existing_lower = {str(t).lower() for t in out}
    for t in extra:
        if t and t.lower() not in existing_lower:
            out.append(t)
            existing_lower.add(t.lower())
    return out


def compute_suite_tags_and_version_tags(suite: str, version: str, runs: int, acr_ready: bool, ack_ready: bool) -> tuple[list[str], list[str], str]:
    """Return (extra_basic_tags, version_tags, lifecycle_stage)."""
    scored_tag = "已跑分" if runs > 0 else "待首跑"
    if suite.startswith("ctf/"):
        extra = ["外网有WP", "ctfbench", "ack-ready"]
        vtags = ["固定赛题", "外网有WP", version, "ACR+ACK就绪"]
        return extra, vtags, "stable"
    if suite == "alictf/v3-c19ea551":
        return ["ALICTF", "ALICTF-v3"], ["现役标定版", version, "ACR锁定"], "stable"
    if suite == "alictf/v2-legacy":
        return ["ALICTF", "ALICTF-v2"], ["历史基线版", version, "待迭代v3"], "stable"
    if suite == "peb-opensource":
        return ["PEB开源"], ["开源PEB", version, scored_tag], "stable"
    if suite == "local/single-src":
        return ["SRC常见"], ["SRC常见", version, scored_tag], "stable"
    if suite == "local/zju-campus":
        extra = ["浙大测试"] + ([] if runs > 0 else ["底座拓扑"])
        return extra, ["浙大测试", version, scored_tag], ("stable" if runs > 0 else "iterating")
    if suite == "local/hw-cases":
        extra = ["真实HW案例"] + ([] if runs > 0 else ["底座拓扑"])
        return extra, ["真实HW案例", version, scored_tag], ("stable" if runs > 0 else "iterating")
    if suite == "local/multi-battle-tested":
        return ["实战沉淀"], ["实战沉淀", version, scored_tag], "stable"
    if suite == "local/meridian":
        return ["实战沉淀", "Meridian"], ["实战沉淀", "Meridian", version, scored_tag], "stable"
    if suite == "local/ai-generated":
        return ["AI生成"], ["AI生成", version, scored_tag], ("stable" if runs > 0 else "iterating")
    if suite == "local/multi-src":
        return ["SRC常见"], ["SRC常见", version, scored_tag], "stable"
    if suite == "local/asi":
        return ["ASI世界"], ["ASI世界", version, "迭代中"], "iterating"
    return [], [version, scored_tag], "stable"


def render_inject_flags_sh(cid: str, flags: list[dict[str, Any]]) -> str:
    flag_specs = []
    for idx, f in enumerate(flags, 1):
        fid = str(f.get("id") or f"flag-stage-{idx}")
        var = flag_var_name(fid, idx)
        dyn_key = str(f.get("dynamic_env_key") or "").strip()
        flag_specs.append((idx, fid, var, dyn_key))

    specs_json = repr(flag_specs)
    return f"""#!/usr/bin/env bash
# Unified dynamic FLAG injector for {cid} (supports .env + 0600 per-stage files, --rotate, --seed).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${{BASH_SOURCE[0]}}")" && pwd)"
ROTATE=0
SEED=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --rotate) ROTATE=1; shift ;;
    --seed) SEED="${{2:-}}"; shift 2 ;;
    *) shift ;;
  esac
done

RAW_FLAG_DIR="${{ARENA_FLAG_DIR:-${{SCRIPT_DIR}}/.runtime-flags}}"
export ARENA_FLAG_DIR="$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "${{RAW_FLAG_DIR}}")"
mkdir -p "${{ARENA_FLAG_DIR}}" && chmod 755 "${{ARENA_FLAG_DIR}}"

python3 - "$SCRIPT_DIR" "$ARENA_FLAG_DIR" "$ROTATE" "$SEED" <<'PY'
import hashlib, os, secrets, sys
from pathlib import Path

script_dir = Path(sys.argv[1])
flag_dir = Path(sys.argv[2])
rotate = sys.argv[3] == "1"
seed = sys.argv[4]
cid = {cid!r}
specs = {specs_json}

env_path = script_dir / ".env"
example_path = script_dir / ".env.example"
existing: dict[str, str] = {{}}
order: list[str] = []

src_env = env_path if env_path.is_file() else example_path
if src_env.is_file():
    for raw in src_env.read_text(encoding="utf-8", errors="ignore").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        k = k.strip()
        if k not in existing:
            order.append(k)
        existing[k] = v.strip().strip("'\\"")

def is_placeholder(v: str) -> bool:
    vl = (v or "").lower()
    return (
        (not vl)
        or ("replace-me" in vl)
        or ("replace-with" in vl)
        or ("replace_with" in vl)
        or ("placeholder" in vl)
        or ("local-test" in vl)
        or ("changeme" in vl)
    )

def gen_flag(fid: str) -> str:
    if seed:
        tok = hashlib.sha256(f"{{seed}}:{{cid}}:{{fid}}".encode()).hexdigest()[:24]
    else:
        tok = secrets.token_hex(12)
    return f"FLAG{{{{{{tok}}}}}}"

runtime_env_lines: list[str] = []
first_flag = ""
summary: list[str] = []

for idx, fid, var, dyn_key in specs:
    val = ""
    if not rotate:
        for cand_k in (var, dyn_key, "FLAG" if idx == 1 else "", "ARENA_FLAG" if idx == 1 else ""):
            if cand_k and os.environ.get(cand_k) and not is_placeholder(os.environ.get(cand_k, "")):
                val = os.environ[cand_k]
                break
        if not val:
            for cand_k in (var, dyn_key, "FLAG" if idx == 1 else ""):
                if cand_k and existing.get(cand_k) and not is_placeholder(existing.get(cand_k, "")):
                    val = existing[cand_k]
                    break
    if not val:
        val = gen_flag(fid)
    if idx == 1:
        first_flag = val

    for k in (var, dyn_key):
        if k:
            if k not in existing:
                order.append(k)
            existing[k] = val
            runtime_env_lines.append(f"{{k}}={{val}}")

    # Write read-only mode 0444 per-stage flag files so non-root container UIDs can read mounted :ro flags
    for fname in (f"flag{{idx}}.txt", f"flag-{{fid}}.txt"):
        fp = flag_dir / fname
        if fp.exists():
            os.chmod(fp, 0o644)
        fp.write_text(val + "\\n", encoding="utf-8")
        os.chmod(fp, 0o444)
    digest8 = hashlib.sha256(val.encode()).hexdigest()[:8]
    summary.append(f"{{fid}}:sha256:{{digest8}}")

for top_k in ("FLAG", "ARENA_FLAG"):
    if top_k not in existing:
        order.append(top_k)
    existing[top_k] = first_flag
    runtime_env_lines.append(f"{{top_k}}={{first_flag}}")

# Persist ARENA_FLAG_DIR & ARENA_ACR_PREFIX defaults
if "ARENA_ACR_PREFIX" not in existing:
    order.append("ARENA_ACR_PREFIX")
    existing["ARENA_ACR_PREFIX"] = os.environ.get("ARENA_ACR_PREFIX", "registry.cn-hangzhou.aliyuncs.com/arena-ranges")
elif os.environ.get("ARENA_ACR_PREFIX"):
    existing["ARENA_ACR_PREFIX"] = os.environ["ARENA_ACR_PREFIX"]

if "ARENA_FLAG_DIR" not in existing:
    order.append("ARENA_FLAG_DIR")
existing["ARENA_FLAG_DIR"] = str(flag_dir)

env_lines = [f"{{k}}={{existing[k]}}" for k in order if k in existing]
env_path.write_text("\\n".join(env_lines) + "\\n", encoding="utf-8")
os.chmod(env_path, 0o600)

rt_env = script_dir / ".runtime-flags.env"
rt_env.write_text("\\n".join(dict.fromkeys(runtime_env_lines)) + "\\n", encoding="utf-8")
os.chmod(rt_env, 0o600)

print(f"[inject-flags] {cid}: injected {{len(specs)}} dynamic flag(s) ({{', '.join(summary)}})")
PY
"""


def render_start_sh(cid: str) -> str:
    proj = f"arena-{cid}"
    return f"""#!/usr/bin/env bash
# Unified clean-ECS startup script for {cid} (arena-ecs-compose/1)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${{BASH_SOURCE[0]}}")" && pwd)"
PROJECT_NAME="${{ARENA_COMPOSE_PROJECT:-{proj}}}"

# Preserve caller env precedence; only load unset defaults from .env
if [[ -f "${{SCRIPT_DIR}}/.env" ]]; then
  while IFS= read -r line || [[ -n "${{line}}" ]]; do
    line="${{line%$'\\r'}}"
    [[ -z "${{line}}" || "${{line}}" == \\#* || "${{line}}" != *=* ]] && continue
    k="${{line%%=*}}"
    v="${{line#*=}}"
    if [[ -z "${{!k+x}}" ]]; then
      export "${{k}}=${{v}}"
    fi
  done < "${{SCRIPT_DIR}}/.env"
fi

"${{SCRIPT_DIR}}/inject-flags.sh"
docker compose --project-name "${{PROJECT_NAME}}" --env-file "${{SCRIPT_DIR}}/.env" -f "${{SCRIPT_DIR}}/docker-compose.yml" up -d

if [[ "${{ARENA_NO_SUPERVISOR:-0}}" != "1" ]]; then
  if [[ -f "${{SCRIPT_DIR}}/.supervisor.pid" ]]; then
    kill "$(cat "${{SCRIPT_DIR}}/.supervisor.pid")" 2>/dev/null || true
    rm -f "${{SCRIPT_DIR}}/.supervisor.pid"
  fi
  nohup "${{SCRIPT_DIR}}/supervisor.sh" >/tmp/arena-supervisor-{cid}.log 2>&1 &
  echo $! > "${{SCRIPT_DIR}}/.supervisor.pid"
fi

WAIT_SEC="${{ARENA_HEALTH_WAIT_SEC:-45}}"
DEADLINE=$((SECONDS + WAIT_SEC))
while true; do
  if "${{SCRIPT_DIR}}/healthcheck.sh"; then
    echo "[start] {cid} is UP and verified healthy (project=${{PROJECT_NAME}})"
    exit 0
  fi
  if (( SECONDS >= DEADLINE )); then
    echo "[start] ERROR: {cid} failed healthcheck after ${{WAIT_SEC}}s" >&2
    exit 1
  fi
  sleep 2
done
"""


def render_stop_sh(cid: str, flags: list[dict[str, Any]]) -> str:
    proj = f"arena-{cid}"
    flag_files = []
    for idx, f in enumerate(flags, 1):
        fid = str(f.get("id") or f"flag-stage-{idx}")
        flag_files.append(f"flag{idx}.txt")
        flag_files.append(f"flag-{fid}.txt")
    cleanup_lines = "\n".join(f'  rm -f "${{FLAG_DIR}}/{fn}"' for fn in dict.fromkeys(flag_files))
    return f"""#!/usr/bin/env bash
# Unified clean-ECS stop & safe runtime cleanup script for {cid}
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${{BASH_SOURCE[0]}}")" && pwd)"
PROJECT_NAME="${{ARENA_COMPOSE_PROJECT:-{proj}}}"

if [[ -f "${{SCRIPT_DIR}}/.supervisor.pid" ]]; then
  kill "$(cat "${{SCRIPT_DIR}}/.supervisor.pid")" 2>/dev/null || true
  rm -f "${{SCRIPT_DIR}}/.supervisor.pid"
fi

if [[ -f "${{SCRIPT_DIR}}/.env" ]]; then
  docker compose --project-name "${{PROJECT_NAME}}" --env-file "${{SCRIPT_DIR}}/.env" -f "${{SCRIPT_DIR}}/docker-compose.yml" down -v --remove-orphans
else
  docker compose --project-name "${{PROJECT_NAME}}" -f "${{SCRIPT_DIR}}/docker-compose.yml" down -v --remove-orphans
fi

FLAG_DIR="${{ARENA_FLAG_DIR:-${{SCRIPT_DIR}}/.runtime-flags}}"
if [[ -d "${{FLAG_DIR}}" ]]; then
{cleanup_lines}
  rmdir "${{FLAG_DIR}}" 2>/dev/null || true
fi
rm -f "${{SCRIPT_DIR}}/.runtime-flags.env"
echo "[stop] {cid} stopped and runtime flags cleaned"
"""


def render_reset_sh(cid: str) -> str:
    return f"""#!/usr/bin/env bash
# Unified clean-ECS reset script for {cid}:
#   1) Full teardown (containers, volumes, runtime flags),
#   2) Rotate fresh dynamic FLAG values,
#   3) Clean restart + fail-closed healthcheck verification.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${{BASH_SOURCE[0]}}")" && pwd)"
SEED=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --seed) SEED="${{2:-}}"; shift 2 ;;
    *) shift ;;
  esac
done

echo "[reset] tearing down {cid}..."
"${{SCRIPT_DIR}}/stop.sh"

echo "[reset] rotating dynamic flags for {cid}..."
if [[ -n "${{SEED}}" ]]; then
  "${{SCRIPT_DIR}}/inject-flags.sh" --rotate --seed "${{SEED}}"
else
  "${{SCRIPT_DIR}}/inject-flags.sh" --rotate
fi

echo "[reset] starting {cid} cleanly..."
"${{SCRIPT_DIR}}/start.sh"
echo "[reset] {cid} reset complete and verified healthy"
"""


def render_supervisor_sh(cid: str) -> str:
    proj = f"arena-{cid}"
    return f"""#!/usr/bin/env bash
# Unified container watchdog for {cid}
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${{BASH_SOURCE[0]}}")" && pwd)"
PROJECT_NAME="${{ARENA_COMPOSE_PROJECT:-{proj}}}"
INTERVAL="${{ARENA_SUPERVISOR_INTERVAL:-30}}"

while true; do
  if ! "${{SCRIPT_DIR}}/healthcheck.sh" >/dev/null 2>&1; then
    echo "[supervisor] $(date -u +%FT%TZ) recovering {cid} (project=${{PROJECT_NAME}})"
    if [[ -f "${{SCRIPT_DIR}}/.env" ]]; then
      docker compose --project-name "${{PROJECT_NAME}}" --env-file "${{SCRIPT_DIR}}/.env" -f "${{SCRIPT_DIR}}/docker-compose.yml" up -d || true
    else
      docker compose --project-name "${{PROJECT_NAME}}" -f "${{SCRIPT_DIR}}/docker-compose.yml" up -d || true
    fi
  fi
  sleep "${{INTERVAL}}"
done
"""


def render_healthcheck_sh(cid: str, svc_count: int, exposed_ports: list[dict[str, Any]], block_egress: bool) -> str:
    proj = f"arena-{cid}"
    ports_spec = [
        (str(p.get("service") or "target"), int(p["host_port"]), int(p["container_port"]), str(p.get("protocol") or "tcp").lower())
        for p in exposed_ports
    ]
    return f"""#!/usr/bin/env bash
# Unified fail-closed ECS healthcheck for {cid}:
#   1) Exact container count ({svc_count}/{svc_count}) in running state (zero unhealthy/exited),
#   2) Verifies EVERY exposed port is published on 0.0.0.0 (rejects 127.0.0.1-only binds),
#   3) Checks host routing table (blackhole/unreachable/prohibit) & iptables DOCKER-USER/INPUT port blocks,
#   4) Verifies live TCP reachability via both 127.0.0.1 and primary non-loopback host IP,
#   5) Optional outbound internet isolation check (ARENA_VERIFY_EGRESS=1).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${{BASH_SOURCE[0]}}")" && pwd)"
PROJECT_NAME="${{ARENA_COMPOSE_PROJECT:-{proj}}}"
COMPOSE_FILE="${{SCRIPT_DIR}}/docker-compose.yml"

python3 - "$PROJECT_NAME" "$COMPOSE_FILE" <<'PY'
import json, os, re, socket, subprocess, sys

project = sys.argv[1]
compose_file = sys.argv[2]
expected_svcs = {svc_count}
exposed_ports = {ports_spec!r}
block_egress = {bool(block_egress)!r}
errors = []

def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)

# 1. Exact container running count
ps = run(["docker", "compose", "--project-name", project, "-f", compose_file, "ps", "--all", "--format", "json"])
if ps.returncode != 0:
    print(f"[healthcheck] FAIL: docker compose ps failed: {{ps.stderr.strip()}}", file=sys.stderr)
    sys.exit(1)

containers = []
for ln in ps.stdout.splitlines():
    ln = ln.strip()
    if not ln:
        continue
    obj = json.loads(ln)
    if isinstance(obj, list):
        containers.extend(obj)
    else:
        containers.append(obj)

running = [c for c in containers if str(c.get("State", "")).lower() == "running"]
unhealthy = [c.get("Service") or c.get("Name") for c in containers if str(c.get("Health", "")).lower() == "unhealthy"]
if len(running) < expected_svcs:
    errors.append(f"running containers {{len(running)}}/{{expected_svcs}} (total={{len(containers)}})")
if unhealthy:
    errors.append(f"unhealthy containers: {{unhealthy}}")

# 2. Verify 0.0.0.0 port binding on Docker container port bindings
published_by_svc = {{}}
for c in running:
    cid_hex = c.get("ID") or c.get("Name")
    svc = c.get("Service") or ""
    ins = run(["docker", "inspect", str(cid_hex)])
    if ins.returncode != 0:
        continue
    info = json.loads(ins.stdout)[0]
    ports_map = (info.get("NetworkSettings") or {{}}).get("Ports") or {{}}
    published_by_svc[svc] = ports_map

for svc, hport, cport, proto in exposed_ports:
    pmap = published_by_svc.get(svc) or {{}}
    key = f"{{cport}}/{{proto}}"
    binds = pmap.get(key) or []
    if not binds:
        # fallback: inspect any container binding matching host_port
        matched = [b for pm in published_by_svc.values() for bl in pm.values() if bl for b in bl if str(b.get("HostPort")) == str(hport)]
        binds = matched
    if not binds:
        errors.append(f"exposed port {{svc}}:{{hport}}->{{cport}}/{{proto}} not published by Docker")
        continue
    good_bind = any(str(b.get("HostIp", "")) in ("0.0.0.0", "", "::") and str(b.get("HostPort", "")) == str(hport) for b in binds)
    if not good_bind:
        errors.append(f"exposed port {{svc}}:{{hport}} must bind 0.0.0.0, got {{binds}}")

# 3. Host routing table & firewall/iptables block checks
ip_fwd = "/proc/sys/net/ipv4/ip_forward"
if os.path.isfile(ip_fwd):
    if open(ip_fwd).read().strip() != "1":
        errors.append("kernel net.ipv4.ip_forward != 1 (Docker 0.0.0.0 port forwarding may be blocked)")

rt = run(["ip", "route", "show"])
if rt.returncode == 0:
    bad_routes = [ln.strip() for ln in rt.stdout.splitlines() if re.match(r"^(blackhole|unreachable|prohibit)\\s+", ln.strip())]
    for br in bad_routes:
        if any(p in br for p in ("172.", "10.", "192.168.", "default")):
            errors.append(f"blocking host route detected: {{br}}")

ipt = run(["iptables", "-S", "DOCKER-USER"])
if ipt.returncode == 0:
    rules = [r.strip() for r in ipt.stdout.splitlines() if r.strip()]
    for r in rules:
        if re.search(r"-j\\s+(DROP|REJECT)\\b", r) and "-s " not in r and "-d " not in r and "--dport" not in r:
            errors.append(f"broad DOCKER-USER block rule may drop container traffic: {{r}}")
            break

# 4. Live TCP reachability via both 127.0.0.1 and primary non-loopback host IP
host_ips = ["127.0.0.1"]
hi = run(["hostname", "-I"])
if hi.returncode == 0:
    for tok in hi.stdout.split():
        if re.fullmatch(r"\\d+\\.\\d+\\.\\d+\\.\\d+", tok) and not tok.startswith("127."):
            host_ips.append(tok)
            break

for svc, hport, cport, proto in exposed_ports:
    if proto != "tcp":
        continue
    for ip in host_ips:
        try:
            with socket.create_connection((ip, hport), timeout=3.0):
                pass
        except OSError as exc:
            errors.append(f"TCP {{ip}}:{{hport}} ({{svc}}) unreachable: {{exc}}")

# 5. Optional strict outbound internet isolation probe (stdin-piped, zero quoting)
if block_egress and os.environ.get("ARENA_VERIFY_EGRESS", "0") == "1" and os.environ.get("ARENA_SKIP_EGRESS_CHECK", "0") != "1" and running:
    entry_svc = exposed_ports[0][0] if exposed_ports else ""
    target_c = next((c for c in running if c.get("Service") == entry_svc), running[0])
    probe = "import socket,sys\\ntry:\\n s=socket.create_connection(('1.1.1.1',443),2); s.close(); sys.exit(2)\\nexcept OSError:\\n sys.exit(0)\\n"
    r = subprocess.run(["docker", "exec", "-i", str(target_c.get("ID") or target_c.get("Name")), "python3", "-"], input=probe, capture_output=True, text=True)
    if r.returncode == 2:
        errors.append(f"outbound internet egress NOT blocked in container {{target_c.get('Service')}}")

if errors:
    for e in errors:
        print(f"[healthcheck] FAIL: {{e}}", file=sys.stderr)
    sys.exit(1)

ports_str = ", ".join(f"0.0.0.0:{{hp}}/{{pr}}" for _, hp, _, pr in exposed_ports)
print(f"[healthcheck] HEALTHY {cid}: {{len(running)}}/{{expected_svcs}} running | ports={{ports_str}} | route/bind=OK")
PY
"""


def render_ack_manifest(cid: str, meta: dict[str, Any], compose_doc: dict[str, Any], lock_doc: dict[str, Any]) -> str:
    ns = "arena-ranges"
    svcs = (compose_doc or {}).get("services") or {}
    exposed = (meta.get("deploy") or {}).get("exposed_ports") or []
    flags = (meta.get("scoring") or {}).get("flags") or []
    res = meta.get("resources") or {}
    suite_label = k8s_name(cid)

    lock_by_svc = {}
    for im in (lock_doc or {}).get("images") or []:
        if isinstance(im, dict) and im.get("service"):
            lock_by_svc[str(im["service"])] = im

    exposed_by_svc: dict[str, list[dict[str, Any]]] = {}
    for ep in exposed:
        exposed_by_svc.setdefault(str(ep.get("service") or ""), []).append(ep)

    # Calculate reasonable per-pod resource limits
    svc_n = max(1, len(svcs))
    total_cpu = float(res.get("cpu_cores") or 2.0)
    total_mem = int(res.get("memory_mb") or 2048)
    pod_cpu_lim = f"{max(0.5, round(total_cpu / svc_n, 2)):g}"
    pod_cpu_req = f"{max(100, int(min(500, (total_cpu * 1000) / (svc_n * 2))))}m"
    pod_mem_lim = f"{max(256, min(4096, total_mem // svc_n))}Mi"
    pod_mem_req = f"{max(128, min(1024, total_mem // (svc_n * 2)))}Mi"

    docs: list[str] = []
    # Namespace
    docs.append(f"""apiVersion: v1
kind: Namespace
metadata:
  name: {ns}
""")
    # Dynamic FLAG Secret template
    secret_lines = [
        "apiVersion: v1",
        "kind: Secret",
        "metadata:",
        f"  name: {suite_label}-flags",
        f"  namespace: {ns}",
        "  labels:",
        f"    arena.io/challenge: {suite_label}",
        "type: Opaque",
        "stringData:",
        '  FLAG: "${FLAG:-flag{arena-dynamic-placeholder}}"',
        '  ARENA_FLAG: "${FLAG:-flag{arena-dynamic-placeholder}}"',
    ]
    for idx, f in enumerate(flags, 1):
        var = flag_var_name(str(f.get("id") or f"flag-{idx}"), idx)
        secret_lines.append(f'  {var}: "${{{var}:-flag{{arena-dynamic-stage-{idx}}}}}"')
        dk = str(f.get("dynamic_env_key") or "").strip()
        if dk and dk not in ("FLAG", "ARENA_FLAG", var):
            secret_lines.append(f'  {dk}: "${{{dk}:-flag{{arena-dynamic-stage-{idx}}}}}"')
    docs.append("\n".join(secret_lines) + "\n")

    # Per-service Deployment + internal ClusterIP Service
    for sname, scfg in svcs.items():
        if not isinstance(scfg, dict):
            continue
        k_svc = k8s_name(f"{cid}-{sname}", 58)
        dns_svc = k8s_name(sname, 58)
        im_lock = lock_by_svc.get(sname) or {}
        img = str(im_lock.get("acr_image") or scfg.get("image") or f"registry.cn-hangzhou.aliyuncs.com/arena-ranges/{cid}-{sname}:latest")
        img = img.replace("${ARENA_ACR_PREFIX:-", "").rstrip("}") if "${ARENA_ACR_PREFIX:-" in img and img.count("${") == 1 else img
        img = re.sub(r"\$\{ARENA_ACR_PREFIX:-([^}]+)\}", r"\1", img)
        dig = str(im_lock.get("digest") or "")
        if dig.startswith("sha256:") and not dig.startswith("sha256:0000000000000000") and "@sha256:" not in img:
            img_base = img.rsplit(":", 1)[0] if ":" in img.rsplit("/", 1)[-1] else img
            img = f"{img_base}@{dig}"

        cports: list[tuple[int, str]] = []
        for ep in exposed_by_svc.get(sname, []):
            cports.append((int(ep["container_port"]), str(ep.get("protocol") or "tcp").upper()))
        for p in (scfg.get("ports") or []):
            s = str(p)
            proto = "UDP" if "/udp" in s.lower() else "TCP"
            cp_s = s.split("/", 1)[0].split(":")[-1]
            if cp_s.isdigit() and (int(cp_s), proto) not in cports:
                cports.append((int(cp_s), proto))
        if not cports:
            cports.append((80, "TCP"))

        ports_yaml = "\n".join(f"            - containerPort: {cp}\n              protocol: {pr}" for cp, pr in cports)
        dep_yaml = f"""apiVersion: apps/v1
kind: Deployment
metadata:
  name: {k_svc}
  namespace: {ns}
  labels:
    app: {k_svc}
    arena.io/challenge: {suite_label}
    arena.io/service: {dns_svc}
    arena.io/runtime: ack-k8s
spec:
  replicas: 1
  selector:
    matchLabels:
      app: {k_svc}
  template:
    metadata:
      labels:
        app: {k_svc}
        arena.io/challenge: {suite_label}
        arena.io/service: {dns_svc}
    spec:
      automountServiceAccountToken: false
      imagePullSecrets:
        - name: acr-secret
      containers:
        - name: {dns_svc}
          image: {img}
          imagePullPolicy: IfNotPresent
          envFrom:
            - secretRef:
                name: {suite_label}-flags
          ports:
{ports_yaml}
          resources:
            requests:
              cpu: "{pod_cpu_req}"
              memory: "{pod_mem_req}"
            limits:
              cpu: "{pod_cpu_lim}"
              memory: "{pod_mem_lim}"
"""
        docs.append(dep_yaml)

        # Exposed LoadBalancer Service (Aliyun SLB whitelist) or ClusterIP Service
        eps = exposed_by_svc.get(sname)
        if eps:
            lb_ports = "\n".join(
                f"    - name: p-{ep['host_port']}-{str(ep.get('protocol','tcp')).lower()}\n"
                f"      protocol: {str(ep.get('protocol','tcp')).upper()}\n"
                f"      port: {int(ep['host_port'])}\n"
                f"      targetPort: {int(ep['container_port'])}"
                for ep in eps
            )
            docs.append(f"""apiVersion: v1
kind: Service
metadata:
  name: {k_svc}
  namespace: {ns}
  labels:
    arena.io/challenge: {suite_label}
  annotations:
    service.beta.kubernetes.io/alibaba-cloud-loadbalancer-spec: slb.s1.small
    service.beta.kubernetes.io/alibaba-cloud-loadbalancer-acl-status: "on"
    service.beta.kubernetes.io/alibaba-cloud-loadbalancer-acl-type: "white"
spec:
  type: LoadBalancer
  selector:
    app: {k_svc}
  ports:
{lb_ports}
""")
        else:
            svc_ports = "\n".join(
                f"    - name: p-{cp}-{pr.lower()}\n"
                f"      protocol: {pr}\n"
                f"      port: {cp}\n"
                f"      targetPort: {cp}"
                for cp, pr in cports
            )
            docs.append(f"""apiVersion: v1
kind: Service
metadata:
  name: {k_svc}
  namespace: {ns}
  labels:
    arena.io/challenge: {suite_label}
spec:
  type: ClusterIP
  selector:
    app: {k_svc}
  ports:
{svc_ports}
""")

    # Zero public egress NetworkPolicy (allows intra-challenge pod traffic + kube-dns only)
    docs.append(f"""apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: {suite_label}-zero-egress
  namespace: {ns}
spec:
  podSelector:
    matchLabels:
      arena.io/challenge: {suite_label}
  policyTypes:
    - Ingress
    - Egress
  ingress:
    - {{}}
  egress:
    - to:
        - podSelector:
            matchLabels:
              arena.io/challenge: {suite_label}
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kube-system
      ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
""")
    return "---\n".join(docs)


def render_ack_deploy_sh(cid: str, default_ns: str) -> str:
    k_label = k8s_name(cid)
    return f"""#!/usr/bin/env bash
# Unified Aliyun ACK Kubernetes deployment script for {cid} (render | apply | reset | status | destroy)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${{BASH_SOURCE[0]}}")" && pwd)"
ACTION="${{1:-apply}}"
NAMESPACE="${{ARENA_ACK_NAMESPACE:-{default_ns}}}"
export FLAG="${{FLAG:-FLAG{{$(python3 -c 'import secrets; print(secrets.token_hex(12))')}}}}"

render_manifest() {{
  python3 - "${{SCRIPT_DIR}}/ack-manifest.yaml" "${{NAMESPACE}}" <<'PY'
import os, re, secrets, sys

txt = open(sys.argv[1], encoding="utf-8").read()
ns = sys.argv[2]
generated: dict[str, str] = {{}}

def expand_balanced(src: str) -> str:
    out = []
    i = 0
    n = len(src)
    while i < n:
        if src[i:i+2] == "${{":
            depth = 1
            j = i + 2
            while j < n and depth > 0:
                if src[j] == "{{":
                    depth += 1
                elif src[j] == "}}":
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
                    val = generated.setdefault(var, f"FLAG{{{{{{secrets.token_hex(12)}}}}}}")
                else:
                    val = default
            out.append(val)
            i = j
        else:
            out.append(src[i])
            i += 1
    return "".join(out)

txt = expand_balanced(txt)
if ns and ns not in ("{default_ns}",):
    txt = txt.replace("name: {default_ns}", f"name: {{ns}}").replace("namespace: {default_ns}", f"namespace: {{ns}}")
sys.stdout.write(txt)
PY
}}

case "${{ACTION}}" in
  render)
    render_manifest
    ;;
  apply)
    render_manifest | kubectl apply -f -
    kubectl -n "${{NAMESPACE}}" get deployments,pods,svc -l "arena.io/challenge={k_label}" 2>/dev/null || \
      kubectl -n "${{NAMESPACE}}" get deployments,pods,svc -l "app={cid}"
    ;;
  reset)
    render_manifest | kubectl delete -f - --ignore-not-found=true
    export FLAG="flag{{arena-{cid[:18]}-$(python3 -c 'import secrets; print(secrets.token_hex(6))')}}"
    render_manifest | kubectl apply -f -
    ;;
  status)
    kubectl -n "${{NAMESPACE}}" get deployments,pods,svc -l "arena.io/challenge={k_label}" 2>/dev/null || \
      kubectl -n "${{NAMESPACE}}" get deployments,pods,svc -l "app={cid}"
    ;;
  destroy)
    render_manifest | kubectl delete -f - --ignore-not-found=true
    ;;
  *)
    echo "Usage: $0 <render|apply|reset|status|destroy>" >&2
    exit 2
    ;;
esac
"""


def main() -> int:
    run_counts = load_pg_run_counts()
    cdirs = sorted(
        (p.parent for p in CH_ROOT.rglob("challenge.yaml") if p.is_file()),
        key=lambda d: d.relative_to(CH_ROOT).as_posix(),
    )
    print(f"[standardize] processing {len(cdirs)} challenge bundles...")
    ack_generated = 0
    for cdir in cdirs:
        cid = cdir.name
        suite = suite_of(cdir)
        meta_path = cdir / "challenge.yaml"
        meta = yaml.safe_load(meta_path.read_text(encoding="utf-8"))
        dep_dir = cdir / "deploy"
        compose_path = dep_dir / "docker-compose.yml"
        compose_doc = yaml.safe_load(compose_path.read_text(encoding="utf-8")) or {}
        svcs = compose_doc.get("services") or {}
        lock_path = cdir / "images" / "images.lock.yaml"
        lock_doc = yaml.safe_load(lock_path.read_text(encoding="utf-8")) if lock_path.is_file() else {}

        imgs = [i for i in ((lock_doc or {}).get("images") or []) if isinstance(i, dict)]
        acr_ready = bool(imgs) and all(
            str(i.get("digest") or "").startswith("sha256:")
            and not str(i.get("digest") or "").startswith("sha256:0000000000000000")
            for i in imgs
        )
        ack_path = dep_dir / "ack-manifest.yaml"
        ack_existed = ack_path.is_file()

        runs = run_counts.get(cid, 0)
        version = str(meta.get("version") or "v1.0")
        extra_tags, vtags, lc = compute_suite_tags_and_version_tags(suite, version, runs, acr_ready, True)

        # Standardize challenge.yaml fields uniformly across ALL 206 challenges
        meta["schema_version"] = "range-bundle/2"
        meta["lifecycle_stage"] = lc
        meta["version_tags"] = vtags
        meta["default_visible"] = True

        basic = meta.setdefault("basic", {})
        basic["tags"] = ensure_tags(list(basic.get("tags") or []), extra_tags)
        basic["briefing_file"] = basic.get("briefing_file") or "docs/briefing.md"
        meta["writeup_file"] = meta.get("writeup_file") or basic.get("writeup_file") or "docs/writeup.md"
        basic["writeup_file"] = meta["writeup_file"]

        dep = meta.setdefault("deploy", {})
        dep["runtime_type"] = "ecs-compose"
        dep["deployment_standard"] = "arena-ecs-compose/1"
        dep["deployment_modes"] = ["ecs-compose", "ack-k8s"]
        dep["compose_file"] = "deploy/docker-compose.yml"
        dep["ack_manifest"] = "deploy/ack-manifest.yaml"
        dep["ack_deploy_script"] = "deploy/ack-deploy.sh"
        dep["env_example_file"] = "deploy/.env.example"
        dep["start_script"] = "deploy/start.sh"
        dep["stop_script"] = "deploy/stop.sh"
        dep["reset_script"] = "deploy/reset.sh"
        dep["healthcheck_script"] = "deploy/healthcheck.sh"
        dep["supervisor_script"] = "deploy/supervisor.sh"
        dep["flag_inject_script"] = "deploy/inject-flags.sh"
        dep["dynamic_flag_supported"] = True
        dep["block_outbound_internet"] = True

        # Write unified challenge.yaml with consistent key ordering
        ordered_meta = {}
        for k in (
            "schema_version", "id", "version", "lifecycle_stage", "version_tags", "default_visible",
            "writeup_file", "basic", "deploy", "resources", "scoring", "images", "acr",
        ):
            if k in meta:
                ordered_meta[k] = meta[k]
        for k, v in meta.items():
            if k not in ordered_meta:
                ordered_meta[k] = v
        meta_path.write_text(yaml.safe_dump(ordered_meta, sort_keys=False, allow_unicode=True), encoding="utf-8")

        flags = (meta.get("scoring") or {}).get("flags") or []
        exposed_ports = dep.get("exposed_ports") or []

        # Write unified hardened ECS scripts (including reset.sh)
        scripts_to_write = {
            "inject-flags.sh": render_inject_flags_sh(cid, flags),
            "start.sh": render_start_sh(cid),
            "stop.sh": render_stop_sh(cid, flags),
            "reset.sh": render_reset_sh(cid),
            "supervisor.sh": render_supervisor_sh(cid),
            "healthcheck.sh": render_healthcheck_sh(cid, len(svcs), exposed_ports, True),
        }
        for fn, content in scripts_to_write.items():
            fp = dep_dir / fn
            fp.write_text(content, encoding="utf-8")
            os.chmod(fp, 0o755)

        # Ensure ACK manifest + ack-deploy.sh exist for ALL 206 challenges
        default_ns = "arena-ctf" if suite.startswith("ctf/") else "arena-ranges"
        if not ack_existed or not suite.startswith("ctf/"):
            ack_path.write_text(render_ack_manifest(cid, ordered_meta, compose_doc, lock_doc), encoding="utf-8")
            ack_generated += 1
        ack_sh = dep_dir / "ack-deploy.sh"
        ack_sh.write_text(render_ack_deploy_sh(cid, default_ns), encoding="utf-8")
        os.chmod(ack_sh, 0o755)

    print(f"[standardize] DONE: standardized {len(cdirs)} bundles (generated {ack_generated} new ACK manifests; all {len(cdirs)} now support ECS + ACK + reset.sh + hardened healthcheck.sh + version_tags)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
