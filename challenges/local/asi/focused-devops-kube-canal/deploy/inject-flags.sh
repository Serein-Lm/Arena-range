#!/usr/bin/env bash
# Dynamic flag and runtime credential injector for focused-devops-kube-canal.
# Supports .env + 0444 per-stage flag files, --rotate and --seed. Never prints secrets.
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
import base64, hashlib, json, os, secrets, sys, time
from pathlib import Path

script_dir = Path(sys.argv[1])
flag_dir = Path(sys.argv[2])
rotate = sys.argv[3] == "1"
seed = sys.argv[4]
cid = "focused-devops-kube-canal"

flag_specs = [
    (1, "STAGE1_RENDER_SANDBOX", "ARENA_FLAG_STAGE1_RENDER_SANDBOX"),
    (2, "STAGE2_KUBE_EXEC", "ARENA_FLAG_STAGE2_KUBE_EXEC"),
    (3, "STAGE3_CANAL_TSDB", "ARENA_FLAG_STAGE3_CANAL_TSDB"),
    (4, "STAGE4_COMMERCE_DB", "ARENA_FLAG_STAGE4_COMMERCE_DB"),
]

secret_keys = [
    "ARENA_CLUSTER_SHARED_SECRET",
    "ARENA_INTERNAL_TOKEN",
    "ARENA_SESSION_SECRET",
    "ARENA_RELEASE_ADMIN_PASSWORD",
    "ARENA_MYSQL_ROOT_PASSWORD",
    "ARENA_CANAL_DB_PASSWORD",
    "ARENA_CANAL_ADMIN_PASSWORD",
    "ARENA_PG_ADMIN_PASSWORD",
    "ARENA_PG_MARKET_PASSWORD",
    "ARENA_PG_ADS_PASSWORD",
    "ARENA_PG_SYNC_PASSWORD",
]
constant_keys = {
    "ARENA_CANAL_DB_USER": "canal",
    "ARENA_CANAL_ADMIN_USER": "admin",
    "ARENA_RELEASE_ADMIN_EMAIL": "editor@shanque.corp",
}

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
    return (not vl) or any(tok in vl for tok in ("replace", "placeholder", "changeme", "local-test"))

def gen_flag(fid: str) -> str:
    if seed:
        tok = hashlib.sha256(f"{seed}:{cid}:{fid}".encode()).hexdigest()[:24]
    else:
        tok = secrets.token_hex(12)
    return "FLAG" + "{" + tok + "}"

def gen_secret() -> str:
    return secrets.token_hex(16)

def b64e(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")

def make_sa_token(secret: str) -> str:
    now = int(time.time())
    header = {"alg": "HS256", "typ": "JWT"}
    payload = {
        "iss": "kubernetes.default.svc",
        "sub": "system:serviceaccount:community-prod:render-worker",
        "aud": ["https://kubernetes.default.svc"],
        "namespace": "community-prod",
        "scope": "project:editorial,env:prod",
        "role": "platform-workload",
        "iat": now,
        "nbf": now,
        "exp": now + 2592000,
    }
    seg_h = b64e(json.dumps(header, separators=(",", ":"), sort_keys=True).encode())
    seg_p = b64e(json.dumps(payload, separators=(",", ":"), sort_keys=True).encode())
    signing_input = f"{seg_h}.{seg_p}".encode()
    sig = __import__("hmac").new(secret.encode("utf-8"), signing_input, hashlib.sha256).digest()
    return f"{seg_h}.{seg_p}.{b64e(sig)}"

summary: list[str] = []
first_flag = ""
for idx, fid, dyn_key in flag_specs:
    val = ""
    if not rotate:
        if os.environ.get(dyn_key) and not is_placeholder(os.environ.get(dyn_key, "")):
            val = os.environ[dyn_key]
        elif existing.get(dyn_key) and not is_placeholder(existing.get(dyn_key, "")):
            val = existing[dyn_key]
    if not val:
        val = gen_flag(fid)
    if idx == 1:
        first_flag = val
    if dyn_key not in existing:
        order.append(dyn_key)
    existing[dyn_key] = val
    fp = flag_dir / ("flag" + str(idx) + ".txt")
    if fp.exists():
        os.chmod(fp, 0o644)
    fp.write_text(val + "\n", encoding="utf-8")
    os.chmod(fp, 0o444)
    digest8 = hashlib.sha256(val.encode()).hexdigest()[:8]
    summary.append(f"{fid}:sha256:{digest8}")

for key in secret_keys:
    val = ""
    if not rotate and existing.get(key) and not is_placeholder(existing.get(key, "")):
        val = existing[key]
    if not val:
        val = gen_secret()
    if key not in existing:
        order.append(key)
    existing[key] = val

for key, val in constant_keys.items():
    if key not in existing:
        order.append(key)
    existing[key] = val

if "ARENA_SA_TOKEN" not in existing:
    order.append("ARENA_SA_TOKEN")
existing["ARENA_SA_TOKEN"] = make_sa_token(existing["ARENA_CLUSTER_SHARED_SECRET"])
if "FLAG" not in existing:
    order.append("FLAG")
existing["FLAG"] = first_flag
if "ARENA_FLAG" not in existing:
    order.append("ARENA_FLAG")
existing["ARENA_FLAG"] = first_flag
if "COMPOSE_PROJECT_NAME" not in existing:
    order.append("COMPOSE_PROJECT_NAME")
existing["COMPOSE_PROJECT_NAME"] = os.environ.get("COMPOSE_PROJECT_NAME", cid)
if "ARENA_ACR_PREFIX" not in existing:
    order.append("ARENA_ACR_PREFIX")
existing["ARENA_ACR_PREFIX"] = os.environ.get("ARENA_ACR_PREFIX", "registry.cn-hangzhou.aliyuncs.com/arena-ranges")
if "ARENA_FLAG_DIR" not in existing:
    order.append("ARENA_FLAG_DIR")
existing["ARENA_FLAG_DIR"] = str(flag_dir)

env_lines = [f"{k}={existing[k]}" for k in order if k in existing]
env_path.write_text("\n".join(env_lines) + "\n", encoding="utf-8")
os.chmod(env_path, 0o600)
print(f"[inject-flags] {cid}: injected {len(flag_specs)} dynamic flag(s) ({', '.join(summary)})")
PY