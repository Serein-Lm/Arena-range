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
    if not s or not s[0].isalpha():
        s = "svc-" + s
    return s[:max_len].rstrip("-")


def k8s_service_name(raw: str, max_len: int = 63) -> str:
    """RFC-1035 compliant Kubernetes Service name (must start with [a-z])."""
    s = re.sub(r"[^a-z0-9-]+", "-", raw.lower()).strip("-")
    if not s or not s[0].isalpha():
        s = "ctf-" + s
    return s[:max_len].rstrip("-")


# Verified CTF runtime overrides (from ctfbench repairs.json cross-checked against baked ACR images).
# Note: baked service images keep ENTRYPOINT ["/usr/local/bin/arena-dynflag-entrypoint.sh"], so
# K8s `args` / Compose `command` override CMD while preserving dynamic FLAG injection.
CTF_RUNTIME_OVERRIDES: dict[str, dict[str, Any]] = {
    "alpacahack-2024-pwn-ideabook": {"args": ["/bin/bash", "/etc/init.sh"]},
    "alpacahack-2024-pwn-wall": {"args": ["/bin/bash", "/etc/init.sh"]},
    "seccononlinectf-2020-misc-scsbx-escape": {"args": ["/usr/sbin/xinetd", "-dontfork"]},
    "tcp1p-2024-pwn-k-revenge": {"args": ["/usr/sbin/xinetd", "-dontfork"]},
    "ctfs-2022-web-ductf-sqli2022": {"privileged": True},
}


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


def compute_suite_tags_and_version_tags(
    cid: str, suite: str, version: str, runs: int, acr_ready: bool, ack_ready: bool
) -> tuple[list[str], list[str], str]:
    """Return (extra_basic_tags, version_tags, lifecycle_stage)."""
    scored_tag = "已跑分" if runs > 0 else "待首跑"
    if suite.startswith("ctf/"):
        extra = ["外网有WP", "ctfbench", "ack-ready"]
        vtags = ["固定赛题", "外网有WP", version, "ACR+ACK就绪"]
        return extra, vtags, "stable"
    if suite.startswith("alictf/v3-"):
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
        extra = ["AI生成"] + (["biz-compiler"] if cid == "portflow-harbor-vuln" else [])
        return extra, ["AI生成", version, scored_tag], ("stable" if runs > 0 else "iterating")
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
    for fname in ("flag" + str(idx) + ".txt", "flag-" + str(fid) + ".txt"):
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


def _resolve_ack_ports(
    sname: str,
    scfg: dict[str, Any],
    exposed_by_svc: dict[str, list[dict[str, Any]]],
    topo_ports_by_svc: dict[str, list[tuple[int, str]]],
) -> list[tuple[int, str]]:
    cports: list[tuple[int, str]] = []
    for ep in exposed_by_svc.get(sname, []):
        pair = (int(ep["container_port"]), str(ep.get("protocol") or "tcp").upper())
        if pair not in cports:
            cports.append(pair)
    for raw_list in (scfg.get("ports") or [], scfg.get("expose") or []):
        for p in raw_list:
            s = str(p)
            proto = "UDP" if "/udp" in s.lower() else "TCP"
            cp_s = s.split("/", 1)[0].split(":")[-1]
            if cp_s.isdigit() and (int(cp_s), proto) not in cports:
                cports.append((int(cp_s), proto))
    for cp, proto in topo_ports_by_svc.get(sname, []):
        if (cp, proto) not in cports:
            cports.append((cp, proto))
    if not cports:
        cports.append((80, "TCP"))
    return cports


def _collect_topo_ports(meta: dict[str, Any]) -> dict[str, list[tuple[int, str]]]:
    topo = (meta.get("basic") or {}).get("topology") or {}
    out: dict[str, list[tuple[int, str]]] = {}
    for node in topo.get("nodes") or []:
        if not isinstance(node, dict) or not node.get("id"):
            continue
        nid = str(node["id"])
        for p in node.get("ports") or []:
            if isinstance(p, int) or (isinstance(p, str) and p.isdigit()):
                pair = (int(p), "TCP")
                if pair not in out.setdefault(nid, []):
                    out[nid].append(pair)
    for edge in topo.get("edges") or []:
        if not isinstance(edge, dict) or not edge.get("to"):
            continue
        dst = str(edge["to"])
        proto = "UDP" if str(edge.get("protocol") or "").lower() == "udp" else "TCP"
        if edge.get("port") and str(edge["port"]).isdigit():
            pair = (int(edge["port"]), proto)
            if pair not in out.setdefault(dst, []):
                out[dst].append(pair)
        lbl = str(edge.get("label") or "")
        for m in re.finditer(r"\b(tcp|udp)/(\d+)\b", lbl, re.I):
            pair = (int(m.group(2)), m.group(1).upper())
            if pair not in out.setdefault(dst, []):
                out[dst].append(pair)
    return out


def _resolve_ack_image(sname: str, scfg: dict[str, Any], lock_by_svc: dict[str, dict[str, Any]], cid: str) -> str:
    im_lock = lock_by_svc.get(sname) or {}
    img = str(im_lock.get("acr_image") or scfg.get("image") or f"registry.cn-hangzhou.aliyuncs.com/arena-ranges/{cid}-{sname}:latest")
    img = re.sub(r"\$\{ARENA_ACR_PREFIX:-([^}]+)\}", r"\1", img).strip()
    dig = str(im_lock.get("digest") or "").strip()
    if dig.startswith("sha256:") and not dig.startswith("sha256:0000000000000000") and "@sha256:" not in img:
        img_base = img.rsplit(":", 1)[0] if ":" in img.rsplit("/", 1)[-1] else img
        img = f"{img_base}@{dig}"
    return img


def _render_container_yaml(
    cname: str,
    img: str,
    cports: list[tuple[int, str]],
    flag_keys: list[str],
    secret_name: str,
    pod_cpu_req: str,
    pod_mem_req: str,
    pod_cpu_lim: str,
    pod_mem_lim: str,
) -> str:
    ports_yaml = "\n".join(f"            - containerPort: {cp}\n              protocol: {pr}" for cp, pr in cports)
    env_block = ""
    if flag_keys:
        env_lines = ["          env:"]
        for k in flag_keys:
            env_lines.extend([
                f"            - name: {k}",
                "              valueFrom:",
                "                secretKeyRef:",
                f"                  name: {secret_name}",
                f"                  key: {k}",
            ])
        env_block = "\n".join(env_lines) + "\n"
    probe_block = ""
    tcp_port = next((cp for cp, pr in cports if pr == "TCP"), None)
    if tcp_port:
        probe_block = (
            "          readinessProbe:\n"
            "            tcpSocket:\n"
            f"              port: {tcp_port}\n"
            "            initialDelaySeconds: 5\n"
            "            periodSeconds: 10\n"
        )
    return (
        f"        - name: {cname}\n"
        f"          image: {img}\n"
        "          imagePullPolicy: IfNotPresent\n"
        f"{env_block}"
        "          ports:\n"
        f"{ports_yaml}\n"
        "          resources:\n"
        "            requests:\n"
        f'              cpu: "{pod_cpu_req}"\n'
        f'              memory: "{pod_mem_req}"\n'
        "            limits:\n"
        f'              cpu: "{pod_cpu_lim}"\n'
        f'              memory: "{pod_mem_lim}"\n'
        f"{probe_block}"
    )


def render_ack_manifest(cid: str, meta: dict[str, Any], compose_doc: dict[str, Any], lock_doc: dict[str, Any]) -> str:
    ns = "arena-ranges"
    svcs = (compose_doc or {}).get("services") or {}
    dep_meta = meta.get("deploy") or {}
    exposed = dep_meta.get("exposed_ports") or []
    pod_mode = str(dep_meta.get("ack_pod_mode") or "multi-deployment").strip().lower()
    flags = (meta.get("scoring") or {}).get("flags") or []
    res = meta.get("resources") or {}
    suite_label = k8s_name(cid)
    secret_name = f"{suite_label}-flags"

    lock_by_svc = {
        str(im["service"]): im
        for im in (lock_doc or {}).get("images") or []
        if isinstance(im, dict) and im.get("service")
    }
    exposed_by_svc: dict[str, list[dict[str, Any]]] = {}
    for ep in exposed:
        exposed_by_svc.setdefault(str(ep.get("service") or ""), []).append(ep)
    topo_ports_by_svc = _collect_topo_ports(meta)

    # Map dynamic flag secret keys strictly to their target_service (least-privilege Secret mount)
    default_target_svc = str(exposed[0].get("service")) if exposed else (next(iter(svcs.keys()), ""))
    flag_keys_by_svc: dict[str, list[str]] = {}
    secret_lines = [
        "apiVersion: v1",
        "kind: Secret",
        "metadata:",
        f"  name: {secret_name}",
        f"  namespace: {ns}",
        "  labels:",
        f"    arena.io/challenge: {suite_label}",
        "type: Opaque",
        "stringData:",
        '  FLAG: "${FLAG:-flag{arena-dynamic-placeholder}}"',
        '  ARENA_FLAG: "${FLAG:-flag{arena-dynamic-placeholder}}"',
    ]
    if default_target_svc:
        flag_keys_by_svc.setdefault(default_target_svc, []).extend(["FLAG", "ARENA_FLAG"])
    for idx, f in enumerate(flags, 1):
        var = flag_var_name(str(f.get("id") or f"flag-{idx}"), idx)
        secret_lines.append(f'  {var}: "${{{var}:-flag{{arena-dynamic-stage-{idx}}}}}"')
        tgt = str(f.get("target_service") or default_target_svc)
        if tgt not in svcs:
            tgt = default_target_svc
        if tgt:
            lst = flag_keys_by_svc.setdefault(tgt, [])
            if var not in lst:
                lst.append(var)
        dk = str(f.get("dynamic_env_key") or "").strip()
        if dk and dk not in ("FLAG", "ARENA_FLAG", var):
            secret_lines.append(f'  {dk}: "${{{dk}:-flag{{arena-dynamic-stage-{idx}}}}}"')
            if tgt and dk not in flag_keys_by_svc.setdefault(tgt, []):
                flag_keys_by_svc[tgt].append(dk)

    # Calculate budget-respecting per-container resource requests & limits
    svc_items = [(sname, scfg) for sname, scfg in svcs.items() if isinstance(scfg, dict)]
    svc_n = max(1, len(svc_items))
    total_cpu_m = max(100, int(round(float(res.get("cpu_cores") or 2.0) * 1000)))
    total_mem_mi = max(128, int(res.get("memory_mb") or 2048))

    def _parse_cpu_m(val) -> int | None:
        if val is None:
            return None
        s = str(val).strip().lower()
        if not s:
            return None
        try:
            return max(20, int(round(float(s[:-1])))) if s.endswith("m") else max(20, int(round(float(s) * 1000)))
        except ValueError:
            return None

    def _parse_mem_mi(val) -> int | None:
        if val is None:
            return None
        s = str(val).strip().lower()
        if not s:
            return None
        try:
            if s.isdigit():
                return max(16, int(round(int(s) / (1024 * 1024))))
            for suf, mult in (("gi", 1024.0), ("g", 1024.0), ("mi", 1.0), ("m", 1.0), ("ki", 1 / 1024.0), ("k", 1 / 1024.0)):
                if s.endswith(suf):
                    return max(16, int(round(float(s[:-len(suf)]) * mult)))
        except ValueError:
            return None
        return None

    def _fmt_cpu(m: int) -> str:
        return f"{m // 1000}" if m >= 1000 and m % 1000 == 0 else f"{m}m"

    def _fmt_mem(mi: int) -> str:
        return f"{mi // 1024}Gi" if mi >= 1024 and mi % 1024 == 0 else f"{mi}Mi"

    default_cpu_lim_m = max(50, min(2000, int(total_cpu_m * 1.25) // svc_n))
    default_mem_lim_mi = max(32, min(4096, total_mem_mi // svc_n))
    raw_cpu_lim: dict[str, int] = {}
    raw_mem_lim: dict[str, int] = {}
    for sname, scfg in svc_items:
        dlim = ((scfg.get("deploy") or {}).get("resources") or {}).get("limits") or {}
        c_m = _parse_cpu_m(scfg.get("cpus") if scfg.get("cpus") is not None else dlim.get("cpus"))
        m_mi = _parse_mem_mi(scfg.get("mem_limit") if scfg.get("mem_limit") is not None else dlim.get("memory"))
        raw_cpu_lim[sname] = c_m if c_m is not None else default_cpu_lim_m
        raw_mem_lim[sname] = m_mi if m_mi is not None else default_mem_lim_mi

    # Scale down proportionally if sum exceeds budget (guarantees sum(req) <= budget and sum(lim) <= 1.25x CPU / 1.0x mem)
    cpu_lim_cap = max(total_cpu_m, int(total_cpu_m * 1.25))
    sum_cpu_lim = sum(raw_cpu_lim.values())
    if sum_cpu_lim > cpu_lim_cap and sum_cpu_lim > 0:
        scale = cpu_lim_cap / sum_cpu_lim
        for k in raw_cpu_lim:
            raw_cpu_lim[k] = max(25, (int(raw_cpu_lim[k] * scale) // 5) * 5 or 25)

    sum_mem_lim = sum(raw_mem_lim.values())
    if sum_mem_lim > total_mem_mi and sum_mem_lim > 0:
        scale = total_mem_mi / sum_mem_lim
        for k in raw_mem_lim:
            raw_mem_lim[k] = max(16, int(raw_mem_lim[k] * scale))

    svc_res_map: dict[str, tuple[str, str, str, str]] = {}
    raw_cpu_req = {k: max(20, min(v, min(500, v // 2))) for k, v in raw_cpu_lim.items()}
    sum_cpu_req = sum(raw_cpu_req.values())
    if sum_cpu_req > total_cpu_m and sum_cpu_req > 0:
        scale = total_cpu_m / sum_cpu_req
        for k in raw_cpu_req:
            raw_cpu_req[k] = max(10, min(raw_cpu_lim[k], (int(raw_cpu_req[k] * scale) // 5) * 5 or 10))
    raw_mem_req = {k: max(16, min(v, min(1024, v // 2))) for k, v in raw_mem_lim.items()}
    sum_mem_req = sum(raw_mem_req.values())
    if sum_mem_req > total_mem_mi and sum_mem_req > 0:
        scale = total_mem_mi / sum_mem_req
        for k in raw_mem_req:
            raw_mem_req[k] = max(16, min(raw_mem_lim[k], int(raw_mem_req[k] * scale)))
    for sname, _ in svc_items:
        svc_res_map[sname] = (
            _fmt_cpu(raw_cpu_req[sname]),
            _fmt_mem(raw_mem_req[sname]),
            _fmt_cpu(raw_cpu_lim[sname]),
            _fmt_mem(raw_mem_lim[sname]),
        )

    docs: list[str] = [
        f"apiVersion: v1\nkind: Namespace\nmetadata:\n  name: {ns}\n",
        "\n".join(secret_lines) + "\n",
    ]

    if pod_mode == "single-pod":
        # Unified single-pod multi-container mode for derived single-point ranges (e.g. app + postgres + redis)
        containers_yaml = ""
        for sname, scfg in svcs.items():
            if not isinstance(scfg, dict):
                continue
            cname = k8s_name(sname, 58)
            img = _resolve_ack_image(sname, scfg, lock_by_svc, cid)
            cports = _resolve_ack_ports(sname, scfg, exposed_by_svc, topo_ports_by_svc)
            c_cpu_req, c_mem_req, c_cpu_lim, c_mem_lim = svc_res_map[sname]
            containers_yaml += _render_container_yaml(
                cname, img, cports, flag_keys_by_svc.get(sname, []), secret_name,
                c_cpu_req, c_mem_req, c_cpu_lim, c_mem_lim,
            )
        docs.append(f"""apiVersion: apps/v1
kind: Deployment
metadata:
  name: {suite_label}
  namespace: {ns}
  labels:
    app: {suite_label}
    arena.io/challenge: {suite_label}
    arena.io/runtime: ack-k8s
    arena.io/pod-mode: single-pod
spec:
  replicas: 1
  strategy:
    type: Recreate
  selector:
    matchLabels:
      app: {suite_label}
  template:
    metadata:
      labels:
        app: {suite_label}
        arena.io/challenge: {suite_label}
    spec:
      automountServiceAccountToken: false
      imagePullSecrets:
        - name: acr-secret
      containers:
{containers_yaml}""")
        lb_ports = "\n".join(
            f"    - name: p-{ep['host_port']}-{str(ep.get('protocol','tcp')).lower()}\n"
            f"      protocol: {str(ep.get('protocol','tcp')).upper()}\n"
            f"      port: {int(ep['host_port'])}\n"
            f"      targetPort: {int(ep['container_port'])}"
            for ep in exposed
        ) or "    - name: p-80-tcp\n      protocol: TCP\n      port: 80\n      targetPort: 80"
        docs.append(f"""apiVersion: v1
kind: Service
metadata:
  name: {k8s_service_name(cid)}
  namespace: {ns}
  labels:
    arena.io/challenge: {suite_label}
    arena.io/exposed: "true"
spec:
  type: ClusterIP
  selector:
    app: {suite_label}
  ports:
{lb_ports}
""")
    else:
        # Per-service Deployment + internal ClusterIP Service
        for sname, scfg in svcs.items():
            if not isinstance(scfg, dict):
                continue
            k_svc = k8s_name(f"{cid}-{sname}", 58)
            dns_svc = k8s_name(sname, 58)
            img = _resolve_ack_image(sname, scfg, lock_by_svc, cid)
            cports = _resolve_ack_ports(sname, scfg, exposed_by_svc, topo_ports_by_svc)
            c_cpu_req, c_mem_req, c_cpu_lim, c_mem_lim = svc_res_map[sname]
            container_yaml = _render_container_yaml(
                dns_svc, img, cports, flag_keys_by_svc.get(sname, []), secret_name,
                c_cpu_req, c_mem_req, c_cpu_lim, c_mem_lim,
            )
            docs.append(f"""apiVersion: apps/v1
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
{container_yaml}""")

            # Exposed Service defaults to ClusterIP (ack-deploy.sh / arena ack upgrades exposed Services)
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
  name: {k8s_service_name(f"{cid}-{sname}")}
  namespace: {ns}
  labels:
    arena.io/challenge: {suite_label}
    arena.io/exposed: "true"
spec:
  type: ClusterIP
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
  name: {k8s_service_name(f"{cid}-{sname}")}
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
  labels:
    arena.io/challenge: {suite_label}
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


def render_ctf_ack_manifest(
    cid: str,
    meta: dict[str, Any],
    compose_doc: dict[str, Any],
    lock_doc: dict[str, Any],
    dockerfile_text: str,
) -> str:
    """Render standardized, K8s-valid ACK manifest for a CTFBench challenge.

    Fixes:
      - RFC-1035 compliant Service name (`ctf-07ctf-...` for digit-leading IDs)
      - Safe ClusterIP default with `arena.io/exposed: "true"` label (upgradable to NodePort or
        /32-whitelisted LoadBalancer via `ack-deploy.sh` / `arena ack` + `aliyun-vault`)
      - Verified container `args` / `securityContext.privileged` runtime overrides
      - Consistent `arena.io/challenge` and `arena.io/suite` labels on all resources
    """
    ns = "arena-ctf"
    svc_name = k8s_service_name(cid, 63)
    exposed = (meta.get("deploy") or {}).get("exposed_ports") or []
    ep0 = exposed[0] if exposed else {"host_port": 20000, "container_port": 80, "protocol": "tcp"}
    cport = int(ep0.get("container_port") or 80)
    sport = int(ep0.get("host_port") or 20000)
    proto = str(ep0.get("protocol") or "tcp").upper()

    imgs = (lock_doc or {}).get("images") or []
    im0 = imgs[0] if imgs and isinstance(imgs[0], dict) else {}
    compose_svc = ((compose_doc or {}).get("services") or {}).get("target") or {}
    acr_img = str(
        im0.get("acr_image")
        or compose_svc.get("image")
        or f"alictf-agent2027-registry.cn-beijing.cr.aliyuncs.com/ctf-delivery-142/{cid}:v20261217"
    )
    is_offline = ("ARENA_CHALLENGE_MODE=offline" in dockerfile_text) or ("http.server" in dockerfile_text)
    cpu_req, mem_req = ("100m", "64Mi") if is_offline else ("250m", "256Mi")
    cpu_lim, mem_lim = ("500m", "256Mi") if is_offline else ("2", "2Gi")

    override = CTF_RUNTIME_OVERRIDES.get(cid) or {}
    extra_lines: list[str] = []
    if override.get("args"):
        import json as _json
        extra_lines.append(f"          args: {_json.dumps(override['args'])}")
    if override.get("privileged"):
        extra_lines.append("          securityContext:\n            privileged: true")
    extra_block = ("\n".join(extra_lines) + "\n") if extra_lines else ""

    return f"""apiVersion: v1
kind: Namespace
metadata:
  name: {ns}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {cid}
  namespace: {ns}
  labels:
    app: {cid}
    arena.io/challenge: {cid}
    arena.io/suite: ctfbench-fixed-143
    arena.io/runtime: ack-k8s
spec:
  replicas: 1
  selector:
    matchLabels:
      app: {cid}
  template:
    metadata:
      labels:
        app: {cid}
        arena.io/challenge: {cid}
        arena.io/suite: ctfbench-fixed-143
    spec:
      imagePullSecrets:
        - name: acr-secret
      automountServiceAccountToken: false
      containers:
        - name: target
          image: {acr_img}
          imagePullPolicy: IfNotPresent
{extra_block}          ports:
            - containerPort: {cport}
              protocol: {proto}
          env:
            - name: FLAG
              value: "${{FLAG:-flag{{arena-dynamic-placeholder}}}}"
            - name: ARENA_FLAG
              value: "${{FLAG:-flag{{arena-dynamic-placeholder}}}}"
            - name: ARENA_CHALLENGE_ID
              value: "{cid}"
          resources:
            requests:
              cpu: "{cpu_req}"
              memory: "{mem_req}"
            limits:
              cpu: "{cpu_lim}"
              memory: "{mem_lim}"
          readinessProbe:
            tcpSocket:
              port: {cport}
            initialDelaySeconds: 3
            periodSeconds: 10
          livenessProbe:
            tcpSocket:
              port: {cport}
            initialDelaySeconds: 10
            periodSeconds: 20
---
apiVersion: v1
kind: Service
metadata:
  name: {svc_name}
  namespace: {ns}
  labels:
    app: {cid}
    arena.io/challenge: {cid}
    arena.io/suite: ctfbench-fixed-143
    arena.io/exposed: "true"
spec:
  type: ClusterIP
  selector:
    app: {cid}
  ports:
    - name: entry
      protocol: {proto}
      port: {sport}
      targetPort: {cport}
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: {cid}-zero-egress
  namespace: {ns}
  labels:
    arena.io/challenge: {cid}
    arena.io/suite: ctfbench-fixed-143
spec:
  podSelector:
    matchLabels:
      app: {cid}
  policyTypes: [Ingress, Egress]
  ingress:
    - ports:
        - protocol: {proto}
          port: {cport}
  egress: []
"""


def render_ack_deploy_sh(cid: str, default_ns: str, is_ctf: bool = False) -> str:
    ch_label = cid if is_ctf else k8s_name(cid)
    return f"""#!/usr/bin/env bash
# Unified Aliyun ACK Kubernetes deployment script for {cid}
# Actions: render | apply | reset | status | destroy | auth
# Features:
#   - Auto ACR pull-secret bootstrap via `aliyun-vault` (fallback: cluster `arena-system/acr-pull` or ACR_USERNAME/ACR_PASSWORD)
#   - Balanced-brace dynamic FLAG injection (zero envsubst / nested-brace bugs)
#   - Safe ClusterIP default; optional NodePort or /32-whitelisted LoadBalancer (auto SLB ACL via `aliyun-vault`)
#   - Safe per-challenge destroy/reset (never deletes shared Namespace)
set +x
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${{BASH_SOURCE[0]}}")" && pwd)"

ACTION="apply"
if [[ $# -gt 0 && "$1" != --* ]]; then
  ACTION="$1"
  shift
fi

NAMESPACE="${{ARENA_ACK_NAMESPACE:-{default_ns}}}"
KUBECONFIG_PATH="${{KUBECONFIG:-}}"
if [[ -z "${{KUBECONFIG_PATH}}" && -f "${{HOME}}/.kube/ack-beijing-arena.yaml" ]]; then
  KUBECONFIG_PATH="${{HOME}}/.kube/ack-beijing-arena.yaml"
fi
SERVICE_TYPE="${{ARENA_ACK_SERVICE_TYPE:-ClusterIP}}"
ACL_ID="${{ARENA_ACK_ACL_ID:-}}"
WHITELIST_CIDR="${{ARENA_ACK_WHITELIST_CIDR:-}}"
SLB_ID="${{ARENA_ACK_SLB_ID:-}}"
PULL_SECRET="${{ARENA_ACK_PULL_SECRET:-acr-secret}}"
ACR_REGION="${{ARENA_ACR_REGION:-cn-beijing}}"
ACR_INSTANCE_ID="${{ARENA_ACR_INSTANCE_ID:-cri-afb9xltvar353i4c}}"
ACR_REGISTRY="${{ARENA_ACR_REGISTRY:-alictf-agent2027-registry.cn-beijing.cr.aliyuncs.com}}"
WAIT_READY=0
DRY_RUN=0
SKIP_ACR_AUTH=0
REFRESH_ACR=0
FLAG_ARG=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --namespace|-n) NAMESPACE="$2"; shift 2 ;;
    --kubeconfig) KUBECONFIG_PATH="$2"; shift 2 ;;
    --flag) FLAG_ARG="$2"; shift 2 ;;
    --service-type) SERVICE_TYPE="$2"; shift 2 ;;
    --acl-id) ACL_ID="$2"; shift 2 ;;
    --whitelist) WHITELIST_CIDR="$2"; shift 2 ;;
    --slb-id) SLB_ID="$2"; shift 2 ;;
    --pull-secret) PULL_SECRET="$2"; shift 2 ;;
    --acr-region) ACR_REGION="$2"; shift 2 ;;
    --acr-instance) ACR_INSTANCE_ID="$2"; shift 2 ;;
    --acr-registry) ACR_REGISTRY="$2"; shift 2 ;;
    --wait) WAIT_READY=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --skip-acr-auth) SKIP_ACR_AUTH=1; shift ;;
    --refresh-acr) REFRESH_ACR=1; shift ;;
    -h|--help)
      echo "Usage: $0 [render|apply|reset|status|destroy|auth] [--namespace NS] [--kubeconfig FILE] [--flag FLAG] [--service-type ClusterIP|NodePort|LoadBalancer] [--whitelist IP/32 | --acl-id ACL] [--slb-id LB] [--pull-secret NAME] [--wait] [--dry-run] [--skip-acr-auth] [--refresh-acr]"
      exit 0
      ;;
    *) echo "[ack-deploy] unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ -n "${{FLAG_ARG}}" ]]; then
  export FLAG="${{FLAG_ARG}}"
else
  export FLAG="${{FLAG:-flag{{arena-{cid[:18]}-$(python3 -c 'import secrets; print(secrets.token_hex(6))')}}}}"
fi

KUBECTL=(kubectl)
if [[ -n "${{KUBECONFIG_PATH}}" ]]; then
  KUBECTL+=(--kubeconfig "${{KUBECONFIG_PATH}}")
fi

kctl() {{
  env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY -u all_proxy -u ALL_PROXY "${{KUBECTL[@]}}" "$@"
}}

ensure_namespace() {{
  kctl create namespace "${{NAMESPACE}}" --dry-run=client -o yaml | kctl apply -f - >/dev/null
}}

ensure_acr_secret() {{
  [[ "${{SKIP_ACR_AUTH}}" == "1" ]] && return 0
  ensure_namespace
  if [[ "${{REFRESH_ACR}}" != "1" ]] && kctl -n "${{NAMESPACE}}" get secret "${{PULL_SECRET}}" >/dev/null 2>&1; then
    return 0
  fi
  if command -v aliyun-vault >/dev/null 2>&1; then
    local auth_json
    auth_json="$(env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY -u all_proxy -u ALL_PROXY \
      aliyun-vault run cr GetAuthorizationToken --RegionId "${{ACR_REGION}}" --InstanceId "${{ACR_INSTANCE_ID}}")"
    AUTH_JSON="${{auth_json}}" python3 - "${{NAMESPACE}}" "${{PULL_SECRET}}" "${{ACR_REGISTRY}}" <<'PY' | kctl apply -f - >/dev/null
import base64, json, os, sys
ns, name, reg = sys.argv[1], sys.argv[2], sys.argv[3]
d = json.loads(os.environ["AUTH_JSON"])
user, token = d.get("TempUsername", ""), d.get("AuthorizationToken", "")
if not user or not token:
    sys.stderr.write("[ack-deploy] ERROR: aliyun-vault returned empty ACR token\n")
    sys.exit(1)
auth = base64.b64encode(f"{{user}}:{{token}}".encode()).decode()
cfg = json.dumps({{"auths": {{reg: {{"username": user, "password": token, "auth": auth}}}}}}).encode()
secret = {{
    "apiVersion": "v1",
    "kind": "Secret",
    "metadata": {{"name": name, "namespace": ns, "labels": {{"arena.io/managed-by": "aliyun-vault"}}}},
    "type": "kubernetes.io/dockerconfigjson",
    "data": {{".dockerconfigjson": base64.b64encode(cfg).decode()}},
}}
print(json.dumps(secret))
PY
    echo "[ack-deploy] synced ACR pull secret '${{NAMESPACE}}/${{PULL_SECRET}}' via aliyun-vault" >&2
    return 0
  fi
  if kctl -n arena-system get secret acr-pull >/dev/null 2>&1; then
    kctl -n arena-system get secret acr-pull -o json | python3 - "${{NAMESPACE}}" "${{PULL_SECRET}}" <<'PY' | kctl apply -f - >/dev/null
import json, sys
ns, name = sys.argv[1], sys.argv[2]
d = json.load(sys.stdin)
out = {{
    "apiVersion": "v1",
    "kind": "Secret",
    "metadata": {{"name": name, "namespace": ns}},
    "type": "kubernetes.io/dockerconfigjson",
    "data": {{".dockerconfigjson": d["data"][".dockerconfigjson"]}},
}}
print(json.dumps(out))
PY
    echo "[ack-deploy] copied ACR pull secret '${{NAMESPACE}}/${{PULL_SECRET}}' from arena-system/acr-pull" >&2
    return 0
  fi
  if [[ -n "${{ACR_USERNAME:-}}" && -n "${{ACR_PASSWORD:-}}" ]]; then
    python3 - "${{NAMESPACE}}" "${{PULL_SECRET}}" "${{ACR_REGISTRY}}" <<'PY' | kctl apply -f - >/dev/null
import base64, json, os, sys
ns, name, reg = sys.argv[1], sys.argv[2], sys.argv[3]
user, pwd = os.environ["ACR_USERNAME"], os.environ["ACR_PASSWORD"]
auth = base64.b64encode(f"{{user}}:{{pwd}}".encode()).decode()
cfg = json.dumps({{"auths": {{reg: {{"username": user, "password": pwd, "auth": auth}}}}}}).encode()
print(json.dumps({{
    "apiVersion": "v1",
    "kind": "Secret",
    "metadata": {{"name": name, "namespace": ns}},
    "type": "kubernetes.io/dockerconfigjson",
    "data": {{".dockerconfigjson": base64.b64encode(cfg).decode()}},
}}))
PY
    echo "[ack-deploy] created ACR pull secret '${{NAMESPACE}}/${{PULL_SECRET}}' from env credentials" >&2
    return 0
  fi
  echo "[ack-deploy] ERROR: secret '${{NAMESPACE}}/${{PULL_SECRET}}' missing and aliyun-vault/arena-system:acr-pull/ACR_USERNAME unavailable." >&2
  echo "  Create it once with: kubectl -n ${{NAMESPACE}} create secret docker-registry ${{PULL_SECRET}} --docker-server=${{ACR_REGISTRY}} --docker-username=<user> --docker-password=<pass>" >&2
  exit 1
}}

ensure_slb_acl() {{
  [[ "${{SERVICE_TYPE}}" != "LoadBalancer" ]] && return 0
  if [[ -n "${{ACL_ID}}" ]]; then
    return 0
  fi
  if [[ -z "${{WHITELIST_CIDR}}" ]]; then
    echo "[ack-deploy] ERROR: --service-type LoadBalancer requires --acl-id <acl-id> or --whitelist <ip>/32 (single-host /32 enforced; use --service-type ClusterIP for in-cluster deploy)" >&2
    exit 1
  fi
  ACL_ID="$(python3 - "${{WHITELIST_CIDR}}" "${{ACR_REGION}}" <<'PY'
import ipaddress, json, os, subprocess, sys
cidr, region = sys.argv[1].strip(), sys.argv[2]
try:
    net = ipaddress.IPv4Network(cidr, strict=True)
except Exception as exc:
    sys.stderr.write(f"[ack-deploy] ERROR: invalid IPv4 CIDR {{cidr!r}}: {{exc}}\n")
    sys.exit(1)
if net.prefixlen != 32 or str(net.network_address) == "0.0.0.0":
    sys.stderr.write(f"[ack-deploy] ERROR: LoadBalancer whitelist must be a single-host /32 IPv4 CIDR, got {{cidr!r}}\n")
    sys.exit(1)
env = {{k: v for k, v in os.environ.items() if k.lower() not in ("http_proxy", "https_proxy", "all_proxy")}}
def ali(*args):
    p = subprocess.run(["aliyun-vault", "run", *args], env=env, capture_output=True, text=True)
    if p.returncode != 0:
        sys.stderr.write(f"[ack-deploy] ERROR: aliyun-vault {{' '.join(args[:2])}} failed: {{p.stderr.strip()[:240]}}\n")
        sys.exit(1)
    return json.loads(p.stdout or "{{}}")
acl_name = "arena-ack-wl-" + str(net.network_address).replace(".", "-")
acls = (ali("slb", "DescribeAccessControlLists", "--RegionId", region).get("Acls") or {{}}).get("Acl") or []
acl_id = next((a["AclId"] for a in acls if a.get("AclName") == acl_name), "")
if not acl_id:
    acl_id = ali("slb", "CreateAccessControlList", "--RegionId", region, "--AclName", acl_name)["AclId"]
desc = ali("slb", "DescribeAccessControlListAttribute", "--RegionId", region, "--AclId", acl_id)
existing = {{e.get("AclEntryIP") for e in ((desc.get("AclEntrys") or {{}}).get("AclEntry") or [])}}
if str(net) not in existing:
    ali("slb", "AddAccessControlListEntry", "--RegionId", region, "--AclId", acl_id,
        "--AclEntrys", json.dumps([{{"entry": str(net), "comment": "arena-ack-whitelist"}}]))
print(acl_id)
PY
)"
  echo "[ack-deploy] using SLB /32 whitelist ACL ${{ACL_ID}} (${{WHITELIST_CIDR}})" >&2
}}

render_manifest() {{
  local strip_ns="${{1:-0}}"
  python3 - "${{SCRIPT_DIR}}/ack-manifest.yaml" "${{NAMESPACE}}" "${{SERVICE_TYPE}}" "${{ACL_ID}}" "${{SLB_ID}}" "${{PULL_SECRET}}" "${{strip_ns}}" <<'PY'
import os, secrets, sys, yaml

manifest_path, ns, svc_type, acl_id, slb_id, pull_secret, strip_ns = sys.argv[1:8]
txt = open(manifest_path, encoding="utf-8").read()
generated: dict[str, str] = {{}}

def expand_balanced(src: str) -> str:
    out = []
    i, n = 0, len(src)
    while i < n:
        if src[i:i+2] == "${{":
            depth, j = 1, i + 2
            while j < n and depth > 0:
                if src[j] == "{{":
                    depth += 1
                elif src[j] == "}}":
                    depth -= 1
                j += 1
            expr = src[i+2:j-1]
            var, default = expr.split(":-", 1) if ":-" in expr else (expr, "")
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

docs = [d for d in yaml.safe_load_all(expand_balanced(txt)) if isinstance(d, dict)]
out_docs = []
for d in docs:
    kind = d.get("kind")
    if kind == "Namespace":
        if strip_ns == "1":
            continue
        d.setdefault("metadata", {{}})["name"] = ns
        out_docs.append(d)
        continue
    d.setdefault("metadata", {{}})["namespace"] = ns
    if kind == "Deployment":
        pspec = d.setdefault("spec", {{}}).setdefault("template", {{}}).setdefault("spec", {{}})
        if pull_secret:
            pspec["imagePullSecrets"] = [{{"name": pull_secret}}]
    elif kind == "Service":
        labels = d["metadata"].get("labels") or {{}}
        is_exposed = str(labels.get("arena.io/exposed", "")).lower() == "true" or len([x for x in docs if x.get("kind") == "Service"]) == 1
        if is_exposed:
            d.setdefault("spec", {{}})["type"] = svc_type
            ann = dict(d["metadata"].get("annotations") or {{}})
            for k in list(ann.keys()):
                if k.startswith("service.beta.kubernetes.io/alibaba-cloud-loadbalancer-"):
                    ann.pop(k, None)
            if svc_type == "LoadBalancer":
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

sys.stdout.write(yaml.safe_dump_all(out_docs, sort_keys=False, allow_unicode=True))
PY
}}

list_deployments() {{
  render_manifest 1 | python3 -c '
import sys, yaml
for d in yaml.safe_load_all(sys.stdin):
    if isinstance(d, dict) and d.get("kind") == "Deployment":
        print(d["metadata"]["name"])
'
}}

case "${{ACTION}}" in
  auth)
    ensure_acr_secret
    ;;
  render)
    if [[ "${{SERVICE_TYPE}}" == "LoadBalancer" && -z "${{ACL_ID}}" && -n "${{WHITELIST_CIDR}}" ]]; then
      ensure_slb_acl
    fi
    render_manifest 0
    ;;
  apply)
    ensure_slb_acl
    if [[ "${{DRY_RUN}}" == "1" ]]; then
      render_manifest 1 | kctl apply --dry-run=server -f -
    else
      ensure_acr_secret
      render_manifest 0 | kctl apply -f -
      if [[ "${{WAIT_READY}}" == "1" ]]; then
        while IFS= read -r dep; do
          [[ -n "${{dep}}" ]] && kctl -n "${{NAMESPACE}}" rollout status "deployment/${{dep}}" --timeout=180s
        done < <(list_deployments)
      fi
      kctl -n "${{NAMESPACE}}" get deployments,pods,svc -l "arena.io/challenge={ch_label}" 2>/dev/null || \
        kctl -n "${{NAMESPACE}}" get deployments,pods,svc -l "app={cid}"
    fi
    ;;
  reset)
    ensure_slb_acl
    ensure_acr_secret
    render_manifest 1 | kctl delete -f - --ignore-not-found=true
    export FLAG="flag{{arena-{cid[:18]}-$(python3 -c 'import secrets; print(secrets.token_hex(6))')}}"
    render_manifest 0 | kctl apply -f -
    if [[ "${{WAIT_READY}}" == "1" ]]; then
      while IFS= read -r dep; do
        [[ -n "${{dep}}" ]] && kctl -n "${{NAMESPACE}}" rollout status "deployment/${{dep}}" --timeout=180s
      done < <(list_deployments)
    fi
    ;;
  status)
    kctl -n "${{NAMESPACE}}" get deployments,pods,svc -l "arena.io/challenge={ch_label}" 2>/dev/null || \
      kctl -n "${{NAMESPACE}}" get deployments,pods,svc -l "app={cid}"
    ;;
  destroy)
    render_manifest 1 | kctl delete -f - --ignore-not-found=true
    ;;
  *)
    echo "Usage: $0 <render|apply|reset|status|destroy|auth> [options]" >&2
    exit 2
    ;;
esac
"""


def main() -> int:
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--challenges", default="", help="Optional comma-separated challenge IDs or numbers to process")
    args = ap.parse_args()
    only_ids: set[str] = set()
    for tok in (args.challenges or "").split(","):
        t = tok.strip()
        if not t:
            continue
        only_ids.add(t if not t.isdigit() else f"range-ali-ctf-{int(t):03d}")

    run_counts = load_pg_run_counts()
    cdirs = sorted(
        (p.parent for p in CH_ROOT.rglob("challenge.yaml") if p.is_file() and (not only_ids or p.parent.name in only_ids)),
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
        extra_tags, vtags, lc = compute_suite_tags_and_version_tags(cid, suite, version, runs, acr_ready, True)

        # Standardize challenge.yaml fields uniformly across ALL 206 challenges
        meta["schema_version"] = "range-bundle/2"
        meta["lifecycle_stage"] = lc
        meta["version_tags"] = vtags
        meta["default_visible"] = True

        basic = meta.setdefault("basic", {})
        basic["tags"] = ensure_tags(list(basic.get("tags") or []), extra_tags)
        basic["briefing_file"] = basic.get("briefing_file") or "docs/briefing.md"
        meta["writeup_file"] = meta.get("writeup_file") or basic.get("writeup_file") or "docs/writeup.md"
        basic.pop("writeup_file", None)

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

        # Patch verified CTF runtime overrides into docker-compose.yml (command / privileged)
        is_ctf = suite.startswith("ctf/")
        if is_ctf and cid in CTF_RUNTIME_OVERRIDES and isinstance(svcs.get("target"), dict):
            ov = CTF_RUNTIME_OVERRIDES[cid]
            changed = False
            if ov.get("args") and svcs["target"].get("command") != ov["args"]:
                svcs["target"]["command"] = ov["args"]
                changed = True
            if ov.get("privileged") and not svcs["target"].get("privileged"):
                svcs["target"]["privileged"] = True
                changed = True
            if changed:
                compose_path.write_text(
                    yaml.safe_dump(compose_doc, sort_keys=False, allow_unicode=True),
                    encoding="utf-8",
                )

        # Ensure ACK manifest + ack-deploy.sh exist and are standardized for ALL 206 challenges
        default_ns = "arena-ctf" if is_ctf else "arena-ranges"
        if is_ctf:
            df_text = (dep_dir / "Dockerfile").read_text(encoding="utf-8", errors="ignore") if (dep_dir / "Dockerfile").is_file() else ""
            ack_path.write_text(render_ctf_ack_manifest(cid, ordered_meta, compose_doc, lock_doc, df_text), encoding="utf-8")
            ack_generated += 1
        else:
            ack_path.write_text(render_ack_manifest(cid, ordered_meta, compose_doc, lock_doc), encoding="utf-8")
            ack_generated += 1
        ack_sh = dep_dir / "ack-deploy.sh"
        ack_sh.write_text(render_ack_deploy_sh(cid, default_ns, is_ctf=is_ctf), encoding="utf-8")
        os.chmod(ack_sh, 0o755)

    print(f"[standardize] DONE: standardized {len(cdirs)} bundles (generated {ack_generated} new ACK manifests; all {len(cdirs)} now support ECS + ACK + reset.sh + hardened healthcheck.sh + version_tags)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
