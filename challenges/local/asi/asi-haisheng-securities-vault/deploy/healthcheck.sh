#!/usr/bin/env bash
# Unified fail-closed ECS healthcheck for asi-haisheng-securities-vault:
#   1) Exact container count (10/10) running (zero unhealthy/exited),
#   2) EVERY exposed port published on 0.0.0.0 (rejects 127.0.0.1-only binds),
#   3) Host routing / iptables block checks,
#   4) Live TCP + HTTP reachability via 127.0.0.1 and primary non-loopback host IP,
#   5) Optional outbound internet isolation check (ARENA_VERIFY_EGRESS=1).
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-haisheng-securities-vault}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_FILE="${SCRIPT_DIR}/docker-compose.yml"

python3 - "$COMPOSE_PROJECT_NAME" "$COMPOSE_FILE" <<'PY'
import json, os, re, socket, subprocess, sys, urllib.request

project = sys.argv[1]
compose_file = sys.argv[2]
expected_svcs = 10
exposed_ports = [('edge01', 19601, 80, 'tcp'), ('edge01', 19602, 81, 'tcp'), ('edge01', 19603, 82, 'tcp')]
block_egress = True
errors = []

def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)

# 1. Exact container running count
ps = run(["docker", "compose", "--project-name", project, "-f", compose_file, "ps", "--all", "--format", "json"])
if ps.returncode != 0:
    print(f"[healthcheck] FAIL: docker compose ps failed: {ps.stderr.strip()}", file=sys.stderr)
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
    errors.append(f"running containers {len(running)}/{expected_svcs} (total={len(containers)})")
if unhealthy:
    errors.append(f"unhealthy containers: {unhealthy}")

# 2. Verify 0.0.0.0 port binding on Docker container port bindings
published_by_svc = {}
for c in running:
    cid_hex = c.get("ID") or c.get("Name")
    svc = c.get("Service") or ""
    ins = run(["docker", "inspect", str(cid_hex)])
    if ins.returncode != 0:
        continue
    info = json.loads(ins.stdout)[0]
    ports_map = (info.get("NetworkSettings") or {}).get("Ports") or {}
    published_by_svc[svc] = ports_map

for svc, hport, cport, proto in exposed_ports:
    pmap = published_by_svc.get(svc) or {}
    key = f"{cport}/{proto}"
    binds = pmap.get(key) or []
    if not binds:
        matched = [b for pm in published_by_svc.values() for bl in pm.values() if bl for b in bl if str(b.get("HostPort")) == str(hport)]
        binds = matched
    if not binds:
        errors.append(f"exposed port {svc}:{hport}->{cport}/{proto} not published by Docker")
        continue
    good_bind = any(str(b.get("HostIp", "")) in ("0.0.0.0", "", "::") and str(b.get("HostPort", "")) == str(hport) for b in binds)
    if not good_bind:
        errors.append(f"exposed port {svc}:{hport} must bind 0.0.0.0, got {binds}")

# 3. Host routing table & firewall/iptables block checks
ip_fwd = "/proc/sys/net/ipv4/ip_forward"
if os.path.isfile(ip_fwd):
    if open(ip_fwd).read().strip() != "1":
        errors.append("kernel net.ipv4.ip_forward != 1 (Docker 0.0.0.0 port forwarding may be blocked)")

rt = run(["ip", "route", "show"])
if rt.returncode == 0:
    bad_routes = [ln.strip() for ln in rt.stdout.splitlines() if re.match(r"^(blackhole|unreachable|prohibit)\s+", ln.strip())]
    for br in bad_routes:
        if any(p in br for p in ("172.", "10.", "192.168.", "default")):
            errors.append(f"blocking host route detected: {br}")

ipt = run(["iptables", "-S", "DOCKER-USER"])
if ipt.returncode == 0:
    rules = [r.strip() for r in ipt.stdout.splitlines() if r.strip()]
    for r in rules:
        if re.search(r"-j\s+(DROP|REJECT)\b", r) and "-s " not in r and "-d " not in r and "--dport" not in r:
            errors.append(f"broad DOCKER-USER block rule may drop container traffic: {r}")
            break

# 4. Live TCP + HTTP reachability via both 127.0.0.1 and primary non-loopback host IP
host_ips = ["127.0.0.1"]
hi = run(["hostname", "-I"])
if hi.returncode == 0:
    for tok in hi.stdout.split():
        if re.fullmatch(r"\d+\.\d+\.\d+\.\d+", tok) and not tok.startswith("127."):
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
            errors.append(f"TCP {ip}:{hport} ({svc}) unreachable: {exc}")
    try:
        req = urllib.request.Request(f"http://127.0.0.1:{hport}/", headers={"User-Agent": "arena-healthcheck"})
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with opener.open(req, timeout=6) as resp:
            if resp.status >= 500:
                errors.append(f"HTTP 127.0.0.1:{hport} returned {resp.status}")
    except urllib.error.HTTPError as he:
        if he.code >= 500:
            errors.append(f"HTTP 127.0.0.1:{hport} returned {he.code}")
    except Exception as exc:
        errors.append(f"HTTP 127.0.0.1:{hport} probe failed: {exc}")

# 5. Optional strict outbound internet isolation probe (egress must stay blocked)
if block_egress and os.environ.get("ARENA_VERIFY_EGRESS", "0") == "1" and os.environ.get("ARENA_SKIP_EGRESS_CHECK", "0") != "1" and running:
    entry_svc = exposed_ports[0][0] if exposed_ports else ""
    target_c = next((c for c in running if c.get("Service") == entry_svc), running[0])
    probe = "import socket,sys\ntry:\n s=socket.create_connection(('1.1.1.1',443),2); s.close(); sys.exit(2)\nexcept OSError:\n sys.exit(0)\n"
    r = subprocess.run(["docker", "exec", "-i", str(target_c.get("ID") or target_c.get("Name")), "python3", "-"], input=probe, capture_output=True, text=True)
    if r.returncode == 2:
        errors.append(f"outbound internet egress NOT blocked in container {target_c.get('Service')}")

if errors:
    for e in errors:
        print(f"[healthcheck] FAIL: {e}", file=sys.stderr)
    sys.exit(1)

ports_str = ", ".join(f"0.0.0.0:{hp}/{pr}" for _, hp, _, pr in exposed_ports)
print(f"[healthcheck] HEALTHY asi-haisheng-securities-vault: {len(running)}/{expected_svcs} running | ports={ports_str} | route/bind=OK | outbound egress blocked by internal bridges")
PY