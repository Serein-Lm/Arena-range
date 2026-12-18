#!/usr/bin/env bash
# Fail-closed ECS healthcheck for focused-chatbi-nl2sql-tenant.
# Any failed command, probe or state mismatch below returns a non-zero exit code:
#   1) Declared services are read from the Compose file itself (docker compose config);
#      the running container set must match it exactly — one container per service,
#      every container `running`, every container with a healthcheck `healthy`;
#      extra, duplicate, foreign, stopped or still-starting containers all FAIL.
#   2) Every exposed port published on 0.0.0.0 (loopback-only binds FAIL) and no
#      non-entry service publishes any host port.
#   3) Runtime bridge isolation matches the Compose declaration: non-public bridges
#      are Docker `internal` networks and containers are attached only to their
#      declared bridges.
#   4) Host routing table & iptables DOCKER-USER block checks (command failure FAILS;
#      ARENA_SKIP_FIREWALL_CHECK=1 explicitly skips hosts without DOCKER-USER access).
#   5) Live TCP reachability via 127.0.0.1 and the primary non-loopback host IP.
#   6) Backend linkage probes through the edge (SPA 200 + healthz + API session 401
#      without a token) on both addresses.
#   7) Outbound internet (egress) isolation probe: runs when ARENA_VERIFY_EGRESS=1
#      unless ARENA_SKIP_EGRESS_CHECK=1; a probe that cannot be executed FAILS.
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-focused-chatbi-nl2sql-tenant}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_FILE="${SCRIPT_DIR}/docker-compose.yml"

python3 - "$COMPOSE_PROJECT_NAME" "$COMPOSE_FILE" <<'PY'
import json, os, re, socket, subprocess, sys, urllib.error, urllib.request

project = sys.argv[1]
compose_file = sys.argv[2]
cid = "focused-chatbi-nl2sql-tenant"
entry_services = {"edge01"}
forbidden_entry_peers = {"mysql-tenants01"}  # data tier must be unreachable from the DMZ bridge
exposed_ports = [("edge01", 19641, 80, "tcp")]
errors = []
notes = []


def run(cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True)
    except OSError as exc:
        class _R:
            returncode, stdout, stderr = 127, "", str(exc)
        return _R()


def fail(msg):
    errors.append(msg)


# 0. Declared service set, straight from the Compose file (authoritative rendered form)
cfg = run(["docker", "compose", "--project-name", project, "-f", compose_file, "config", "--format", "json"])
if cfg.returncode != 0:
    print(f"[healthcheck] FAIL: docker compose config failed: {cfg.stderr.strip()}", file=sys.stderr)
    sys.exit(1)
try:
    doc = json.loads(cfg.stdout)
except ValueError as exc:
    print(f"[healthcheck] FAIL: docker compose config output is not JSON: {exc}", file=sys.stderr)
    sys.exit(1)

services = doc.get("services") or {}
declared = sorted(services)
if not services:
    print("[healthcheck] FAIL: docker-compose.yml declares no services", file=sys.stderr)
    sys.exit(1)
expected_svcs = len(declared)
if entry_services - set(declared):
    fail(f"entry service(s) {sorted(entry_services - set(declared))} missing from docker-compose.yml")

# service -> bridge names (Compose prefixes network names with the project unless a fixed name is set)
proj = str(doc.get("name") or project)
declared_nets = {s: sorted(v.get("networks") or {}) for s, v in services.items()}
internal_expected = {
    (n.get("name") or f"{proj}_{k}")
    for k, n in (doc.get("networks") or {}).items()
    if (n or {}).get("internal") is True
}
has_healthcheck = {s: bool((v or {}).get("healthcheck")) for s, v in services.items()}


# 1. Container set must equal the declared service set
ps = run(["docker", "compose", "--project-name", project, "-f", compose_file, "ps", "--all", "--format", "json"])
if ps.returncode != 0:
    print(f"[healthcheck] FAIL: docker compose ps failed: {ps.stderr.strip()}", file=sys.stderr)
    sys.exit(1)

containers = []
raw = ps.stdout.strip()
if raw:
    try:
        parsed = json.loads(raw)  # newer Compose emits one JSON array
        items = parsed if isinstance(parsed, list) else [parsed]
    except ValueError:
        items = []
        for ln in raw.splitlines():
            ln = ln.strip()
            if not ln:
                continue
            try:
                obj = json.loads(ln)  # older Compose emits one JSON object per line
            except ValueError:
                fail(f"unparseable docker compose ps line: {ln[:120]}")
                continue
            items.extend(obj if isinstance(obj, list) else [obj])
    containers = [c for c in items if isinstance(c, dict)]

by_svc = {}
for c in containers:
    by_svc.setdefault(str(c.get("Service") or ""), []).append(c)

for svc in declared:
    cs = by_svc.get(svc, [])
    if len(cs) != 1:
        fail(f"service {svc}: expected exactly 1 container, found {len(cs)}")
        continue
    c = cs[0]
    state = str(c.get("State") or "").lower()
    if state != "running":
        fail(f"service {svc}: container state is '{state or 'unknown'}' (expected running)")
    if has_healthcheck.get(svc):
        health = str(c.get("Health") or "").lower()
        if health != "healthy":
            fail(f"service {svc}: container health is '{health or 'none'}' (expected healthy)")
for svc in sorted(set(by_svc) - set(declared)):
    fail(f"unexpected container(s) for undeclared service '{svc or '?'}': {[c.get('Name') for c in by_svc[svc]]}")
if len(containers) != expected_svcs:
    fail(f"total containers {len(containers)} != declared services {expected_svcs}")
running = [c for c in containers if str(c.get("State") or "").lower() == "running"]
notes.append(f"containers={len(containers)}/{expected_svcs} running={len(running)}")


# 2/3. Per-container inspect: port bindings and bridge attachment
def cid_of(c):
    return str(c.get("ID") or c.get("Name") or "")


published = {}
attachments = {}
for c in containers:
    svc = str(c.get("Service") or "")
    ins = run(["docker", "inspect", cid_of(c)])
    if ins.returncode != 0:
        fail(f"docker inspect failed for {svc}/{cid_of(c)}: {ins.stderr.strip()[:160]}")
        continue
    try:
        info = json.loads(ins.stdout)[0]
    except (ValueError, IndexError, KeyError) as exc:
        fail(f"docker inspect returned invalid data for {svc}: {exc}")
        continue
    ns = info.get("NetworkSettings") or {}
    published[svc] = ns.get("Ports") or {}
    attachments[svc] = sorted((ns.get("Networks") or {}).keys())
    if not ns.get("Networks"):
        fail(f"service {svc}: container is attached to no network")

for svc, hport, cport, proto in exposed_ports:
    binds = (published.get(svc) or {}).get(f"{cport}/{proto}") or []
    if not any(str(b.get("HostIp", "")) in ("0.0.0.0", "") and str(b.get("HostPort", "")) == str(hport) for b in binds):
        fail(f"exposed port {svc}:{hport}->{cport}/{proto} is not published on 0.0.0.0 (got {binds})")
for svc, pmap in published.items():
    if svc in entry_services:
        continue
    leaked = {k: v for k, v in pmap.items() if v}
    if leaked:
        fail(f"non-entry service {svc} publishes host ports {leaked}")

net_ins = run(["docker", "network", "inspect", *sorted(internal_expected)]) if internal_expected else None
actual_internal = set()
if net_ins is not None:
    if net_ins.returncode != 0:
        fail(f"docker network inspect failed: {net_ins.stderr.strip()[:160]}")
    else:
        try:
            for n in json.loads(net_ins.stdout):
                if n.get("Name") in internal_expected and n.get("Internal") is True:
                    actual_internal.add(n["Name"])
        except ValueError as exc:
            fail(f"docker network inspect returned invalid data: {exc}")
for name in sorted(internal_expected - actual_internal):
    fail(f"bridge {name} is not a Docker internal network (egress or cross-zone reachability possible)")

# Resolve short aliases from docker compose config to real network names via the containers' attachments.
for svc, short_nets in declared_nets.items():
    got = attachments.get(svc)
    if got is None:
        continue
    want = sorted((doc.get("networks") or {}).get(n, {}).get("name") or f"{proj}_{n}" for n in short_nets)
    if got != want:
        fail(f"service {svc} is attached to {got}, declared {want}")
# The DMZ edge must have no direct bridge to the data tier (declared isolation invariant).
entry_nets = set()
for s in entry_services:
    entry_nets.update(attachments.get(s) or [])
for svc in sorted(forbidden_entry_peers):
    shared = entry_nets & set(attachments.get(svc) or [])
    if shared:
        fail(f"entry service shares bridge(s) {sorted(shared)} with data-tier service {svc}")
notes.append(f"internal_bridges={len(actual_internal)}/{len(internal_expected)}")


# 4. Host routing table & firewall block checks
def host_cmd(name, argv):
    r = run(argv)
    if r.returncode != 0:
        fail(f"{name} check could not run ({' '.join(argv)}): {r.stderr.strip()[:120] or f'rc={r.returncode}'}")
        return None
    return r.stdout

rt_out = host_cmd("routing table", ["ip", "route", "show"])
if rt_out is not None:
    for ln in rt_out.splitlines():
        ln = ln.strip()
        if re.match(r"^(blackhole|unreachable|prohibit)\s+", ln) and any(p in ln for p in ("172.", "10.", "192.168.", "default")):
            fail(f"blocking host route detected: {ln}")

if os.environ.get("ARENA_SKIP_FIREWALL_CHECK", "0") == "1":
    notes.append("firewall-check=skipped(ARENA_SKIP_FIREWALL_CHECK=1)")
else:
    ipt = host_cmd("DOCKER-USER firewall", ["iptables", "-S", "DOCKER-USER"])
    if ipt is not None:
        for r in ipt.splitlines():
            r = r.strip()
            if re.search(r"-j\s+(DROP|REJECT)\b", r) and "-s " not in r and "-d " not in r and "--dport" not in r:
                fail(f"broad DOCKER-USER block rule may drop container traffic: {r}")
                break


# 5. Live TCP reachability via loopback and primary non-loopback host IP
host_ips = ["127.0.0.1"]
hi_out = host_cmd("host address", ["hostname", "-I"])
if hi_out is not None:
    external = next((t for t in hi_out.split() if re.fullmatch(r"\d+\.\d+\.\d+\.\d+", t) and not t.startswith("127.")), None)
    if external is None:
        fail("no non-loopback IPv4 host address found (cannot verify the contestant-facing listener)")
    else:
        host_ips.append(external)
for svc, hport, cport, proto in exposed_ports:
    if proto != "tcp":
        continue
    for ip in host_ips:
        try:
            with socket.create_connection((ip, hport), timeout=3.0):
                pass
        except OSError as exc:
            fail(f"TCP {ip}:{hport} ({svc}) unreachable: {exc}")


# 6. Backend linkage probes through the edge, on every verified address
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def probe(url, method="GET"):
    req = urllib.request.Request(url, method=method, headers={"Content-Type": "application/json"})
    try:
        with opener.open(req, timeout=8) as resp:
            return resp.status, resp.read(65536)
    except urllib.error.HTTPError as he:
        return he.code, b""
    except Exception as exc:  # connection refused, timeout, TLS/proxy errors ...
        return 0, str(exc).encode()


for ip in host_ips:
    base = f"http://{ip}:19641"
    code, body = probe(f"{base}/")
    if code != 200 or b"<div id=\"root\"" not in body:
        fail(f"SPA probe {base}/ status={code} (expected 200 with the workspace root element)")
    code, _ = probe(f"{base}/healthz")
    if code != 200:
        fail(f"edge healthz probe {base}/healthz status={code} (expected 200)")
    code, _ = probe(f"{base}/api/v1/auth/session")
    if code != 401:
        fail(f"API session probe {base}/api/v1/auth/session status={code} (expected 401 without token)")
    code, _ = probe(f"{base}/api/v1/chatbi/templates")
    if code != 403:
        fail(f"chatbi gateway probe {base}/api/v1/chatbi/templates status={code} (expected 403 without workspace client header)")


# 7. Outbound internet (egress) isolation probe from the entry container
if os.environ.get("ARENA_SKIP_EGRESS_CHECK", "0") == "1":
    notes.append("egress-check=skipped(ARENA_SKIP_EGRESS_CHECK=1)")
elif os.environ.get("ARENA_VERIFY_EGRESS", "0") == "1":
    entry_c = next((c for c in running if str(c.get("Service") or "") == "edge01"), None)
    if entry_c is None:
        fail("egress probe skipped: entry container is not running")
    else:
        # busybox wget in the nginx-alpine entry image; the marker proves the probe itself executed.
        marker = "ARENA_EGRESS_RC="
        probe = f"wget -T 3 -q -O /dev/null http://1.1.1.1/ >/dev/null 2>&1; echo '{marker}'$?"
        r = run(["docker", "exec", cid_of(entry_c), "sh", "-c", probe])
        m = re.search(re.escape(marker) + r"(\d+)", r.stdout)
        if r.returncode != 0 or not m:
            fail(f"egress probe could not be executed in {cid_of(entry_c)}: rc={r.returncode} {r.stderr.strip()[:120]}")
        elif m.group(1) == "0":
            fail(f"outbound internet egress NOT blocked in container {entry_c.get('Service')}")
        else:
            notes.append("egress=blocked")


if errors:
    for e in errors:
        print(f"[healthcheck] FAIL: {e}", file=sys.stderr)
    sys.exit(1)
print(f"[healthcheck] HEALTHY {cid}: {' | '.join(notes)} | ports=0.0.0.0:19641/tcp | route/bind/linkage=OK")
PY
