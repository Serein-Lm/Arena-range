#!/usr/bin/env bash
# Unified fail-closed ECS healthcheck for asi-changxing-mobility-geo:
#   1) Exact container count (11/11) in running state (zero unhealthy/exited),
#   2) Verifies EVERY exposed port is published on 0.0.0.0 (rejects 127.0.0.1-only binds),
#   3) Checks host routing table (blackhole/unreachable/prohibit) & iptables DOCKER-USER port blocks,
#   4) Verifies live TCP reachability via both 127.0.0.1 and primary non-loopback host IP,
#   5) Business-plane HTTP probes through the entry gateway (portal + proxied API),
#   6) Optional outbound internet isolation check (ARENA_VERIFY_EGRESS=1).
# STRICT fail-closed contract: any container-count mismatch, any failed probe
# command (docker inspect / ip route / iptables / hostname -I / egress exec),
# a missing non-loopback host address, or malformed probe output exits non-zero.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-asi-changxing-mobility-geo}"
COMPOSE_FILE="${SCRIPT_DIR}/docker-compose.yml"

python3 - "$COMPOSE_PROJECT_NAME" "$COMPOSE_FILE" <<'PY'
import json, os, re, socket, subprocess, sys, urllib.request

project = sys.argv[1]
compose_file = sys.argv[2]
expected_svcs = 11
exposed_ports = [('edge01', 19611, 80, 'tcp'), ('edge01', 19612, 81, 'tcp'), ('edge01', 19613, 82, 'tcp')]
block_egress = True
errors = []

def run(cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True)
    except OSError as exc:
        # Probe binary missing/unusable: fail closed with a synthetic rc=127.
        return subprocess.CompletedProcess(cmd, 127, "", f"probe command unavailable: {exc}")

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
    try:
        obj = json.loads(ln)
    except json.JSONDecodeError as exc:
        print(f"[healthcheck] FAIL: docker compose ps returned malformed JSON: {exc}", file=sys.stderr)
        sys.exit(1)
    if isinstance(obj, list):
        containers.extend(obj)
    else:
        containers.append(obj)

running = [c for c in containers if str(c.get("State", "")).lower() == "running"]
unhealthy = [c.get("Service") or c.get("Name") for c in containers if str(c.get("Health", "")).lower() == "unhealthy"]
if len(running) != expected_svcs or len(containers) != expected_svcs:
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
        errors.append(f"docker inspect failed for {svc or cid_hex} (rc={ins.returncode}): {ins.stderr.strip()[:160]}")
        continue
    try:
        info = json.loads(ins.stdout)[0]
    except (json.JSONDecodeError, IndexError, TypeError) as exc:
        errors.append(f"docker inspect returned malformed JSON for {svc or cid_hex}: {exc}")
        continue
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
if rt.returncode != 0:
    errors.append(f"host routing probe failed (ip route show rc={rt.returncode}): {rt.stderr.strip()[:160]}")
else:
    bad_routes = [ln.strip() for ln in rt.stdout.splitlines() if re.match(r"^(blackhole|unreachable|prohibit)\s+", ln.strip())]
    for br in bad_routes:
        if any(p in br for p in ("172.", "10.", "192.168.", "default")):
            errors.append(f"blocking host route detected: {br}")

ipt = run(["iptables", "-S", "DOCKER-USER"])
if ipt.returncode != 0:
    errors.append(f"firewall probe failed (iptables -S DOCKER-USER rc={ipt.returncode}): {ipt.stderr.strip()[:160]}")
else:
    rules = [r.strip() for r in ipt.stdout.splitlines() if r.strip()]
    for r in rules:
        if re.search(r"-j\s+(DROP|REJECT)\b", r) and "-s " not in r and "-d " not in r and "--dport" not in r:
            errors.append(f"broad DOCKER-USER block rule may drop container traffic: {r}")
            break

# 4. Live TCP reachability via both 127.0.0.1 and primary non-loopback host IP
host_ips = ["127.0.0.1"]
hi = run(["hostname", "-I"])
if hi.returncode != 0:
    errors.append(f"host address probe failed (hostname -I rc={hi.returncode}): {hi.stderr.strip()[:160]}")
else:
    non_loopback = [tok for tok in hi.stdout.split() if re.fullmatch(r"\d+\.\d+\.\d+\.\d+", tok) and not tok.startswith("127.")]
    if not non_loopback:
        errors.append("no non-loopback host IPv4 address found; external 0.0.0.0 reachability cannot be verified")
    else:
        host_ips.append(non_loopback[0])

for svc, hport, cport, proto in exposed_ports:
    if proto != "tcp":
        continue
    for ip in host_ips:
        try:
            with socket.create_connection((ip, hport), timeout=3.0):
                pass
        except OSError as exc:
            errors.append(f"TCP {ip}:{hport} ({svc}) unreachable: {exc}")

# 5. Business-plane HTTP probes through the entry gateway
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
for hport, path in ((19611, "/"), (19612, "/"), (19613, "/"), (19612, "/gw-driver/v1/health")):
    try:
        with opener.open(f"http://127.0.0.1:{hport}{path}", timeout=6) as resp:
            body = resp.read(4096)
            if resp.status != 200 or not body:
                errors.append(f"business probe :{hport}{path} returned HTTP {resp.status} ({len(body)} bytes)")
    except Exception as exc:
        errors.append(f"business probe :{hport}{path} failed: {exc}")

# 6. Optional strict outbound internet isolation probe (internal node must have no egress)
if block_egress and os.environ.get("ARENA_VERIFY_EGRESS", "0") == "1" and os.environ.get("ARENA_SKIP_EGRESS_CHECK", "0") != "1" and running:
    target_c = next((c for c in running if c.get("Service") == "app01"), running[0])
    # exit 3 = probe tool unavailable (cannot verify); exit 2 = egress succeeded
    probe = "command -v wget >/dev/null 2>&1 || exit 3; wget -q -T 4 -O /dev/null http://1.1.1.1/ 2>/dev/null && exit 2 || exit 0"
    r = subprocess.run(["docker", "exec", str(target_c.get("ID") or target_c.get("Name")), "sh", "-c", probe], capture_output=True, text=True)
    if r.returncode == 2:
        errors.append(f"outbound internet egress NOT blocked in container {target_c.get('Service')}")
    elif r.returncode != 0:
        errors.append(f"egress isolation probe could not run in container {target_c.get('Service')} (rc={r.returncode}): {r.stderr.strip()[:160]}")

if errors:
    for e in errors:
        print(f"[healthcheck] FAIL: {e}", file=sys.stderr)
    sys.exit(1)

ports_str = ", ".join(f"0.0.0.0:{hp}/{pr}" for _, hp, _, pr in exposed_ports)
print(f"[healthcheck] HEALTHY asi-changxing-mobility-geo: {len(running)}/{expected_svcs} running | ports={ports_str} | route/bind/business=OK")
PY