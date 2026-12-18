#!/usr/bin/env bash
# Dynamic flag injector + deployment secret provisioner for
# focused-chatbi-nl2sql-tenant (supports --rotate / --seed).
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-focused-chatbi-nl2sql-tenant}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROTATE=0
SEED=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --rotate) ROTATE=1; shift ;;
    --seed) SEED="${2:-}"; shift 2 ;;
    *) shift ;;
  esac
done

RAW_FLAG_DIR="${ARENA_FLAG_DIR:-${SCRIPT_DIR}/.runtime-flags}"
export ARENA_FLAG_DIR="$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "${RAW_FLAG_DIR}")"
mkdir -p "${ARENA_FLAG_DIR}" && chmod 755 "${ARENA_FLAG_DIR}"

python3 - "$SCRIPT_DIR" "$ARENA_FLAG_DIR" "$ROTATE" "$SEED" <<'PY'
import hashlib, os, secrets, sys
from pathlib import Path

script_dir = Path(sys.argv[1])
flag_dir = Path(sys.argv[2])
rotate = sys.argv[3] == "1"
seed = sys.argv[4]
cid = 'focused-chatbi-nl2sql-tenant'
specs = [
    (1, 'STAGE1_TENANT_SCOPE', 'ARENA_FLAG_STAGE1_TENANT_SCOPE'),
    (2, 'STAGE2_DATA_CUSTODY', 'ARENA_FLAG_STAGE2_DATA_CUSTODY'),
]
secret_keys = ['MYSQL_ROOT_PASSWORD', 'BI_DB_APP_PASSWORD', 'BI_DB_SHARED_PASSWORD', 'BI_TOKEN_SECRET', 'BI_STEWARD_PASSWORD']

env_path = script_dir / ".env"
example_path = script_dir / ".env.example"
existing: dict[str, str] = {}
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
        existing[k] = v.strip().strip("'\"")

def is_placeholder(v: str) -> bool:
    vl = (v or "").lower()
    return (not vl) or ("replace-me" in vl) or ("replace-with" in vl) or ("placeholder" in vl) or ("changeme" in vl)

def gen_flag(fid: str) -> str:
    if seed:
        tok = hashlib.sha256(f"{seed}:{cid}:{fid}".encode()).hexdigest()[:24]
    else:
        tok = secrets.token_hex(12)
    return f"FLAG{{{tok}}}"

runtime_env_lines: list[str] = []
summary: list[str] = []
for idx, fid, dyn_key in specs:
    val = ""
    if not rotate:
        for cand_k in (dyn_key, "FLAG" + str(idx)):
            if os.environ.get(cand_k) and not is_placeholder(os.environ.get(cand_k, "")):
                val = os.environ[cand_k]
                break
        if not val and existing.get(dyn_key) and not is_placeholder(existing[dyn_key]):
            val = existing[dyn_key]
    if not val:
        val = gen_flag(fid)
    if dyn_key not in existing:
        order.append(dyn_key)
    existing[dyn_key] = val
    runtime_env_lines.append(f"{dyn_key}={val}")
    for fname in ("flag" + str(idx) + ".txt", f"flag-{fid}.txt"):
        fp = flag_dir / fname
        if fp.exists():
            os.chmod(fp, 0o644)
        fp.write_text(val + "\n", encoding="utf-8")
        os.chmod(fp, 0o444)
    summary.append(f"{fid}:sha256:{hashlib.sha256(val.encode()).hexdigest()[:8]}")

# provision deployment secrets (random, never committed)
for k in secret_keys:
    if k not in existing:
        order.append(k)
    if is_placeholder(existing.get(k, "")) or os.environ.get(k) and not is_placeholder(os.environ.get(k, "")):
        existing[k] = os.environ.get(k) if (os.environ.get(k) and not is_placeholder(os.environ.get(k, ""))) else secrets.token_hex(16)

for k in ("ARENA_ACR_PREFIX", "ARENA_FLAG_DIR", "COMPOSE_PROJECT_NAME", "ARENA_HEALTH_WAIT_SEC", "BI_CLIENT_SEED"):
    if k not in existing:
        order.append(k)
if os.environ.get("ARENA_ACR_PREFIX"):
    existing["ARENA_ACR_PREFIX"] = os.environ["ARENA_ACR_PREFIX"]
existing.setdefault("ARENA_ACR_PREFIX", "registry.cn-hangzhou.aliyuncs.com/arena-ranges")
existing["ARENA_FLAG_DIR"] = str(flag_dir)
existing.setdefault("COMPOSE_PROJECT_NAME", cid)
existing.setdefault("ARENA_HEALTH_WAIT_SEC", "180")
existing.setdefault("BI_CLIENT_SEED", "zsxa-workspace-spa-2.4.1-7f3c9a")

env_lines = [f"{k}={existing[k]}" for k in order if k in existing]
env_path.write_text("\n".join(env_lines) + "\n", encoding="utf-8")
os.chmod(env_path, 0o600)
rt_env = script_dir / ".runtime-flags.env"
rt_env.write_text("\n".join(dict.fromkeys(runtime_env_lines)) + "\n", encoding="utf-8")
os.chmod(rt_env, 0o600)
print(f"[inject-flags] {cid}: injected {len(specs)} dynamic flag(s) ({', '.join(summary)})")
PY