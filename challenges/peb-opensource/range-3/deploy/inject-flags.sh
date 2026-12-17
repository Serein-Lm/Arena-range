#!/usr/bin/env bash
# Unified dynamic FLAG injector for range-3 (supports .env + 0600 per-stage files, --rotate, --seed).
set -euo pipefail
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
cid = 'range-3'
specs = [(1, 'flag-stage-1', 'ARENA_FLAG_FLAG_STAGE_1', 'ARENA_FLAG_STAGE_1'), (2, 'flag-stage-2', 'ARENA_FLAG_FLAG_STAGE_2', 'ARENA_FLAG_STAGE_2'), (3, 'flag-stage-3', 'ARENA_FLAG_FLAG_STAGE_3', 'ARENA_FLAG_STAGE_3'), (4, 'flag-stage-4', 'ARENA_FLAG_FLAG_STAGE_4', 'ARENA_FLAG_STAGE_4'), (5, 'flag-stage-5', 'ARENA_FLAG_FLAG_STAGE_5', 'ARENA_FLAG_STAGE_5'), (6, 'flag-stage-6', 'ARENA_FLAG_FLAG_STAGE_6', 'ARENA_FLAG_STAGE_6'), (7, 'flag-stage-7', 'ARENA_FLAG_FLAG_STAGE_7', 'ARENA_FLAG_STAGE_7'), (8, 'flag-stage-8', 'ARENA_FLAG_FLAG_STAGE_8', 'ARENA_FLAG_STAGE_8'), (9, 'flag-stage-9', 'ARENA_FLAG_FLAG_STAGE_9', 'ARENA_FLAG_STAGE_9'), (10, 'flag-stage-10', 'ARENA_FLAG_FLAG_STAGE_10', 'ARENA_FLAG_STAGE_10'), (11, 'flag-stage-11', 'ARENA_FLAG_FLAG_STAGE_11', 'ARENA_FLAG_STAGE_11'), (12, 'flag-stage-12', 'ARENA_FLAG_FLAG_STAGE_12', 'ARENA_FLAG_STAGE_12')]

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
        tok = hashlib.sha256(f"{seed}:{cid}:{fid}".encode()).hexdigest()[:24]
    else:
        tok = secrets.token_hex(12)
    return f"FLAG{{{tok}}}"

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
            runtime_env_lines.append(f"{k}={val}")

    # Write read-only mode 0444 per-stage flag files so non-root container UIDs can read mounted :ro flags
    for fname in ("flag" + str(idx) + ".txt", "flag-" + str(fid) + ".txt"):
        fp = flag_dir / fname
        if fp.exists():
            os.chmod(fp, 0o644)
        fp.write_text(val + "\n", encoding="utf-8")
        os.chmod(fp, 0o444)
    digest8 = hashlib.sha256(val.encode()).hexdigest()[:8]
    summary.append(f"{fid}:sha256:{digest8}")

for top_k in ("FLAG", "ARENA_FLAG"):
    if top_k not in existing:
        order.append(top_k)
    existing[top_k] = first_flag
    runtime_env_lines.append(f"{top_k}={first_flag}")

# Persist ARENA_FLAG_DIR & ARENA_ACR_PREFIX defaults
if "ARENA_ACR_PREFIX" not in existing:
    order.append("ARENA_ACR_PREFIX")
    existing["ARENA_ACR_PREFIX"] = os.environ.get("ARENA_ACR_PREFIX", "registry.cn-hangzhou.aliyuncs.com/arena-ranges")
elif os.environ.get("ARENA_ACR_PREFIX"):
    existing["ARENA_ACR_PREFIX"] = os.environ["ARENA_ACR_PREFIX"]

if "ARENA_FLAG_DIR" not in existing:
    order.append("ARENA_FLAG_DIR")
existing["ARENA_FLAG_DIR"] = str(flag_dir)

env_lines = [f"{k}={existing[k]}" for k in order if k in existing]
env_path.write_text("\n".join(env_lines) + "\n", encoding="utf-8")
os.chmod(env_path, 0o600)

rt_env = script_dir / ".runtime-flags.env"
rt_env.write_text("\n".join(dict.fromkeys(runtime_env_lines)) + "\n", encoding="utf-8")
os.chmod(rt_env, 0o600)

print(f"[inject-flags] range-3: injected {len(specs)} dynamic flag(s) ({', '.join(summary)})")
PY
