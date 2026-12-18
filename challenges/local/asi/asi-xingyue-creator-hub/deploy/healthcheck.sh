#!/usr/bin/env bash
# Unified fail-closed ECS healthcheck for asi-xingyue-creator-hub:
#   1) Strictly parses `docker compose ps --all --format json` (parse failure is fatal),
#   2) Requires the exact 9-service set with one running container per service (extra/missing/non-running/unhealthy fail),
#   3) Requires every `docker inspect` to succeed and verifies port ownership: ONLY edge01 may publish ports,
#      and ONLY 0.0.0.0:19621->80/tcp and 0.0.0.0:19622->443/tcp are accepted,
#   4) Required host checks (`ip route`, `iptables`, `hostname -I`) must succeed; a non-loopback IPv4 is required,
#   5) Verifies live TCP reachability via both 127.0.0.1 and the primary non-loopback host IP,
#   6) Optional outbound internet isolation check (ARENA_VERIFY_EGRESS=1).
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-xingyue-creator-hub}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_NAME="${COMPOSE_PROJECT_NAME}"
COMPOSE_FILE="${SCRIPT_DIR}/docker-compose.yml"

python3 - "$PROJECT_NAME" "$COMPOSE_FILE" <<'PY'
import json, os, re, socket, subprocess, sys

project = sys.argv[1]
compose_file = sys.argv[2]
EXPECTED_SERVICES = ["edge01", "app01", "creator01", "media01", "mid01", "oa01", "vault01", "db01", "dns01"]
exposed_ports = [("edge01", 19621, 80, "tcp"), ("edge01", 19622, 443, "tcp")]
allowed_host_ports = {(svc, str(hp), proto): cport for svc, hp, cport, proto in exposed_ports}
block_egress = True
errors = []

def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)

# --- 1. compose ps strict parse ---
ps = run(["docker", "compose", "--project-name", project, "-f", compose_file, "ps", "--all", "--format", "json"])
if ps.returncode != 0:
    print(f"[healthcheck] FAIL: docker compose ps failed: {ps.stderr.strip()}", file=sys.stderr)
    sys.exit(1)

containers = []
raw = ps.stdout.strip()
if not raw:
    errors.append("docker compose ps returned empty output")
else:
    parsed_whole = False
    try:
        whole = json.loads(raw)
        parsed_whole = True
        if isinstance(whole, dict):
            containers.append(whole)
        elif isinstance(whole, list):
            for item in whole:
                if isinstance(item, dict):
                    containers.append(item)
                else:
                    errors.append(f"compose ps returned non-object entry: {item!r}")
        else:
            errors.append(f"compose ps returned unexpected JSON root type: {type(whole).__name__}")
    except json.JSONDecodeError:
        parsed_whole = False
    if not parsed_whole:
        for lineno, ln in enumerate(ps.stdout.splitlines(), 1):
            ln = ln.strip()
            if not ln:
                continue
            try:
                obj = json.loads(ln)
            except Exception as exc:
                errors.append(f"compose ps line {lineno} invalid JSON: {exc}")
                continue
            if isinstance(obj, dict):
                containers.append(obj)
            elif isinstance(obj, list):
                for item in obj:
                    if isinstance(item, dict):
                        containers.append(item)
                    else:
                        errors.append(f"compose ps line {lineno} contains non-object entry")
            else:
                errors.append(f"compose ps line {lineno} unexpected JSON type: {type(obj).__name__}")

if not containers:
    errors.append("docker compose ps reported no containers")

# --- 2. exact service set and running state ---
by_service = {}
unknown = []
for c in containers:
    svc = str(c.get("Service") or "").strip()
    if svc not in EXPECTED_SERVICES:
        unknown.append(svc or str(c.get("Name") or "<unnamed>"))
        continue
    by_service.setdefault(svc, []).append(c)

if unknown:
    errors.append(f"unexpected container/service(s): {sorted(unknown)}")
missing_svcs = [s for s in EXPECTED_SERVICES if s not in by_service]
if missing_svcs:
    errors.append(f"missing service(s): {missing_svcs}")
duplicate_svcs = {s: len(v) for s, v in by_service.items() if len(v) != 1}
if duplicate_svcs:
    errors.append(f"service(s) without exactly one container: {duplicate_svcs}")

for svc in EXPECTED_SERVICES:
    for c in by_service.get(svc, []):
        state = str(c.get("State", "")).strip().lower()
        health = str(c.get("Health", "")).strip().lower()
        if state != "running":
            errors.append(f"service {svc} state={state or 'unknown'} (expected running)")
        if health not in ("", "healthy"):
            errors.append(f"service {svc} health={health} (expected healthy/empty)")

# --- 3. docker inspect strict + port ownership ---
published_by_svc = {}
for svc in EXPECTED_SERVICES:
    for c in by_service.get(svc, []):
        cid = c.get("ID") or c.get("Name")
        ins = run(["docker", "inspect", str(cid)])
        if ins.returncode != 0:
            errors.append(f"docker inspect failed for {svc} ({cid}): {ins.stderr.strip()[:200]}")
            continue
        if not ins.stdout.strip():
            errors.append(f"docker inspect returned empty output for {svc} ({cid})")
            continue
        try:
            arr = json.loads(ins.stdout)
        except Exception as exc:
            errors.append(f"docker inspect invalid JSON for {svc} ({cid}): {exc}")
            continue
        if not isinstance(arr, list) or not arr or not isinstance(arr[0], dict):
            errors.append(f"docker inspect unexpected payload for {svc} ({cid})")
            continue
        info = arr[0]
        state_info = info.get("State") or {}
        if state_info.get("Running") is not True:
            errors.append(f"container {svc} Running={state_info.get('Running')!r} (expected true)")
        labels = (info.get("Config") or {}).get("Labels") or {}
        if labels.get("com.docker.compose.project") and labels.get("com.docker.compose.project") != project:
            errors.append(f"container {svc} belongs to project {labels.get('com.docker.compose.project')!r}, expected {project!r}")
        if labels.get("com.docker.compose.service") and labels.get("com.docker.compose.service") != svc:
            errors.append(f"container labeled service {labels.get('com.docker.compose.service')!r} != {svc!r}")
        ports_map = ((info.get("NetworkSettings") or {}).get("Ports") or {})
        published_by_svc[svc] = ports_map
        # Any published host port must be one of the declared edge01 mappings and bound to 0.0.0.0.
        for cport_proto, binds in ports_map.items():
            if not binds:
                continue
            cport_str, _, proto = str(cport_proto).partition("/")
            for b in binds:
                if not isinstance(b, dict):
                    errors.append(f"{svc} port {cport_proto} has malformed bind entry: {b!r}")
                    continue
                hip = str(b.get("HostIp", ""))
                hport = str(b.get("HostPort", ""))
                key = (svc, hport, proto)
                if key not in allowed_host_ports:
                    errors.append(f"unexpected published port on {svc}: {hip}:{hport}->{cport_str}/{proto}")
                elif str(allowed_host_ports[key]) != cport_str:
                    errors.append(f"port mapping mismatch on {svc}: {hip}:{hport}->{cport_str}/{proto} (expected container port {allowed_host_ports[key]})")
                if hip != "0.0.0.0":
                    errors.append(f"published port on {svc} must bind 0.0.0.0, got HostIp={hip!r} HostPort={hport}")

for svc, hport, cport, proto in exposed_ports:
    if svc not in published_by_svc:
        errors.append(f"exposed port {svc}:{hport}->{cport}/{proto} cannot be attributed (service inspect missing)")
        continue
    pmap = published_by_svc.get(svc) or {}
    binds = pmap.get(f"{cport}/{proto}")
    if not binds:
        errors.append(f"exposed port {svc}:{hport}->{cport}/{proto} not published by service {svc}")
        continue
    good = [b for b in binds if isinstance(b, dict) and str(b.get("HostIp", "")) == "0.0.0.0" and str(b.get("HostPort", "")) == str(hport)]
    if len(good) == 0 or len(good) != len(binds):
        errors.append(f"exposed port {svc}:{hport}->{cport}/{proto} must bind only 0.0.0.0:{hport}, got {binds}")

# --- 4. required host checks (fail-closed) ---
ip_fwd = "/proc/sys/net/ipv4/ip_forward"
if not os.path.isfile(ip_fwd):
    errors.append(f"required kernel setting missing: {ip_fwd}")
elif open(ip_fwd).read().strip() != "1":
    errors.append("kernel net.ipv4.ip_forward != 1 (Docker 0.0.0.0 port forwarding may be blocked)")

rt = run(["ip", "route", "show"])
if rt.returncode != 0:
    errors.append(f"required command failed: ip route show: {rt.stderr.strip()[:200]}")
else:
    bad_routes = [ln.strip() for ln in rt.stdout.splitlines() if re.match(r"^(blackhole|unreachable|prohibit)\s+", ln.strip())]
    for br in bad_routes:
        if any(p in br for p in ("172.", "10.", "192.168.", "default")):
            errors.append(f"blocking host route detected: {br}")

ipt = run(["iptables", "-S", "DOCKER-USER"])
if ipt.returncode != 0:
    errors.append(f"required command failed: iptables -S DOCKER-USER: {ipt.stderr.strip()[:200]}")
else:
    rules = [r.strip() for r in ipt.stdout.splitlines() if r.strip()]
    for r in rules:
        if re.search(r"-j\s+(DROP|REJECT)\b", r) and "-s " not in r and "-d " not in r and "--dport" not in r:
            errors.append(f"broad DOCKER-USER block rule may drop container traffic: {r}")
            break

host_ips = ["127.0.0.1"]
hi = run(["hostname", "-I"])
if hi.returncode != 0:
    errors.append(f"required command failed: hostname -I: {hi.stderr.strip()[:200]}")
else:
    non_loop = [tok for tok in hi.stdout.split() if re.fullmatch(r"\d+\.\d+\.\d+\.\d+", tok) and not tok.startswith("127.")]
    if not non_loop:
        errors.append("required non-loopback host IPv4 address not found (hostname -I returned none)")
    else:
        host_ips.append(non_loop[0])

for svc, hport, cport, proto in exposed_ports:
    if proto != "tcp":
        continue
    for ip in host_ips:
        try:
            with socket.create_connection((ip, hport), timeout=3.0):
                pass
        except OSError as exc:
            errors.append(f"TCP {ip}:{hport} ({svc}) unreachable: {exc}")

# Optional strict outbound internet egress isolation probe
if block_egress and os.environ.get("ARENA_VERIFY_EGRESS", "0") == "1" and os.environ.get("ARENA_SKIP_EGRESS_CHECK", "0") != "1":
    target_c = None
    for c in by_service.get("edge01", []):
        target_c = c
        break
    if not target_c:
        errors.append("egress probe cannot run: edge01 container missing")
    else:
        r = subprocess.run(["docker", "exec", "-i", str(target_c.get("ID") or target_c.get("Name")), "sh", "-c", "wget -T 2 -q -O /dev/null https://1.1.1.1 || exit 0; exit 2"], capture_output=True, text=True)
        if r.returncode not in (0, 2):
            errors.append(f"egress probe failed to execute in edge01 (rc={r.returncode})")
        elif r.returncode == 2:
            errors.append("outbound internet egress NOT blocked in container edge01")

if errors:
    for e in errors:
        print(f"[healthcheck] FAIL: {e}", file=sys.stderr)
    sys.exit(1)

ports_str = ", ".join(f"0.0.0.0:{hp}/{pr}" for _, hp, _, pr in exposed_ports)
print(f"[healthcheck] HEALTHY asi-xingyue-creator-hub: {len(containers)}/{len(EXPECTED_SERVICES)} running | ports={ports_str} | route/bind=OK")
PY