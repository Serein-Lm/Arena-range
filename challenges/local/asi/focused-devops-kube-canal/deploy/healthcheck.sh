#!/usr/bin/env bash
# Unified fail-closed ECS healthcheck for focused-devops-kube-canal:
#   1) Exact 11-service container set running (no exited/created/restarting/starting/unhealthy),
#   2) Every exposed port published exclusively on 0.0.0.0 per target service,
#   3) Kernel forwarding, host routing table and DOCKER-USER firewall checks (fail closed),
#   4) Live TCP + HTTP /healthz (status=ok) reachability via loopback and primary host IP,
#   5) Optional outbound internet isolation check (ARENA_VERIFY_EGRESS=1).
set -euo pipefail
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-focused-devops-kube-canal}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_NAME="${COMPOSE_PROJECT_NAME}"
COMPOSE_FILE="${SCRIPT_DIR}/docker-compose.yml"

python3 - "$PROJECT_NAME" "$COMPOSE_FILE" <<'PY'
import json, os, re, socket, subprocess, sys, urllib.request

project = sys.argv[1]
compose_file = sys.argv[2]
expected_services = sorted([
    "edge01", "shop01", "ads01", "east01", "edit01", "canaladm01",
    "sync01", "pg01", "review01", "west01", "dns01",
])
expected_svcs = len(expected_services)
exposed_ports = [('edge01', 19671, 80, 'tcp'), ('shop01', 19672, 80, 'tcp'), ('ads01', 19673, 80, 'tcp')]
block_egress = True
errors = []


def run(cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True)
    except Exception as exc:
        class R:
            returncode = 127
            stdout = ""
            stderr = str(exc)
        return R()


def fail_now(msg: str) -> None:
    print(f"[healthcheck] FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


ps = run(["docker", "compose", "--project-name", project, "-f", compose_file, "ps", "--all", "--format", "json"])
if ps.returncode != 0:
    fail_now(f"docker compose ps failed (rc={ps.returncode}): {ps.stderr.strip()}")

containers = []
for idx, ln in enumerate(ps.stdout.splitlines(), 1):
    ln = ln.strip()
    if not ln:
        continue
    try:
        obj = json.loads(ln)
    except Exception as exc:
        fail_now(f"docker compose ps line {idx} is not valid JSON: {exc}")
    if isinstance(obj, list):
        containers.extend(obj)
    elif isinstance(obj, dict):
        containers.append(obj)
    else:
        fail_now(f"docker compose ps line {idx} has unexpected JSON type: {type(obj).__name__}")

if not containers:
    fail_now("docker compose ps returned zero containers")

by_service = {}
for c in containers:
    if not isinstance(c, dict):
        fail_now(f"container record is not an object: {c!r}")
    svc = str(c.get("Service") or "").strip()
    if not svc:
        fail_now(f"container record missing Service field: {c!r}")
    if svc in by_service:
        errors.append(f"duplicate container for service {svc}")
    by_service[svc] = c

observed_services = sorted(by_service.keys())
if observed_services != expected_services:
    missing = sorted(set(expected_services) - set(observed_services))
    extra = sorted(set(observed_services) - set(expected_services))
    errors.append(f"service set mismatch: observed={observed_services} missing={missing} extra={extra}")

for svc in expected_services:
    c = by_service.get(svc)
    if not c:
        continue
    state = str(c.get("State") or "").strip().lower()
    health = str(c.get("Health") or "").strip().lower()
    status = str(c.get("Status") or "").strip().lower()
    if state != "running":
        errors.append(f"service {svc} state={state or '<empty>'} (must be running)")
    if health in ("starting", "unhealthy"):
        errors.append(f"service {svc} health={health} (must not be starting/unhealthy)")
    if state != "running" and ("restarting" in status or "exited" in status or "created" in status):
        errors.append(f"service {svc} status={status} is not healthy running state")

published_by_svc = {}
for svc in expected_services:
    c = by_service.get(svc)
    if not c:
        continue
    cid_hex = c.get("ID") or c.get("Name")
    if not cid_hex:
        fail_now(f"container record for {svc} has neither ID nor Name")
    ins = run(["docker", "inspect", str(cid_hex)])
    if ins.returncode != 0:
        fail_now(f"docker inspect failed for {svc} ({cid_hex}): {ins.stderr.strip()}")
    try:
        arr = json.loads(ins.stdout)
    except Exception as exc:
        fail_now(f"docker inspect JSON parse failed for {svc}: {exc}")
    if not isinstance(arr, list) or len(arr) != 1 or not isinstance(arr[0], dict):
        fail_now(f"docker inspect returned unexpected payload for {svc}")
    info = arr[0]
    st = info.get("State") or {}
    if str(st.get("Status") or "").lower() != "running" or st.get("Running") is not True:
        errors.append(f"docker inspect service {svc} State.Status={st.get('Status')!r} Running={st.get('Running')!r}")
    if st.get("Restarting") is True:
        errors.append(f"docker inspect service {svc} is restarting")
    if st.get("Dead") is True:
        errors.append(f"docker inspect service {svc} is dead")
    h = st.get("Health")
    if isinstance(h, dict):
        hs = str(h.get("Status") or "").lower()
        if hs and hs != "healthy":
            errors.append(f"service {svc} container health={hs}")
    published_by_svc[svc] = (info.get("NetworkSettings") or {}).get("Ports") or {}

for svc, hport, cport, proto in exposed_ports:
    pmap = published_by_svc.get(svc)
    if pmap is None:
        errors.append(f"exposed port {svc}:{hport}->{cport}/{proto} has no inspected network settings")
        continue
    key = f"{cport}/{proto}"
    binds = pmap.get(key) or []
    if not binds:
        errors.append(f"exposed port {svc}:{hport}->{cport}/{proto} not published on service {svc} (ports={pmap})")
        continue
    if len(binds) != 1:
        errors.append(f"exposed port {svc}:{hport}->{cport}/{proto} has {len(binds)} bindings, expected 1: {binds}")
        continue
    b = binds[0] or {}
    host_ip = str(b.get("HostIp") or "")
    host_port = str(b.get("HostPort") or "")
    if host_ip != "0.0.0.0" or host_port != str(hport):
        errors.append(f"exposed port {svc}:{hport} must bind 0.0.0.0:{hport}, got {host_ip or '<empty>'}:{host_port or '<empty>'}")

internal_probes = {
    "edge01": ["curl", "-sf", "-m", "4", "http://127.0.0.1:80/healthz"],
    "shop01": ["curl", "-sf", "-m", "4", "http://127.0.0.1:80/healthz"],
    "ads01": ["curl", "-sf", "-m", "4", "http://127.0.0.1:80/healthz"],
    "east01": ["curl", "-sf", "-m", "4", "http://127.0.0.1:8080/healthz"],
    "edit01": ["curl", "-sf", "-m", "4", "http://127.0.0.1:8080/healthz"],
    "canaladm01": ["curl", "-sf", "-m", "4", "http://127.0.0.1:8080/healthz"],
    "sync01": ["curl", "-sf", "-m", "4", "http://127.0.0.1:22110/healthz"],
    "review01": ["curl", "-sf", "-m", "4", "http://127.0.0.1:8080/healthz"],
    "west01": ["curl", "-sf", "-m", "4", "http://127.0.0.1:8080/healthz"],
    "pg01": ["pg_isready", "-h", "127.0.0.1", "-p", "5432", "-U", "postgres"],
    "dns01": ["python3", "-c", "import socket; s=socket.create_connection(('127.0.0.1',53),3); s.close()"],
}
for svc in expected_services:
    c = by_service.get(svc)
    if not c:
        continue
    cid = c.get("ID") or c.get("Name")
    if not cid:
        errors.append(f"internal probe missing container id for {svc}")
        continue
    probe = internal_probes.get(svc)
    if probe:
        pr = run(["docker", "exec", str(cid), *probe])
        if pr.returncode != 0:
            errors.append(f"internal health probe failed for {svc} (rc={pr.returncode}): {(pr.stderr or pr.stdout).strip()[:160]}")

# Fail-closed PG business schema readiness: pg_isready alone can pass while the
# entrypoint schema init never ran (roles missing / custody seed absent), which
# silently degrades every market/ads business API to 503.
c = by_service.get("pg01")
if c:
    cid = c.get("ID") or c.get("Name")
    if not cid:
        errors.append("pg schema readiness probe missing container id for pg01")
    else:
        sql = (
            "SELECT (SELECT count(*) FROM pg_roles WHERE rolname IN ('market_app','ads_app','canal_sync'))::text"
            " || '|' || (SELECT count(*) FROM custody.protected_custody_records WHERE payload <> 'custody-record-pending')::text"
        )
        pr = run(["docker", "exec", str(cid), "psql", "-U", "postgres", "-d", "commerce", "-Atc", sql])
        out = (pr.stdout or "").strip()
        parts = out.split("|")
        ready = pr.returncode == 0 and len(parts) == 2 and parts[0] == "3" and parts[1].isdigit() and int(parts[1]) >= 1
        if not ready:
            errors.append(f"pg01 business schema not ready (roles|custody={out or '<empty>'}, rc={pr.returncode}): {(pr.stderr or '').strip()[:160]}")

ip_fwd = "/proc/sys/net/ipv4/ip_forward"
if not os.path.isfile(ip_fwd):
    errors.append(f"{ip_fwd} missing")
else:
    try:
        if open(ip_fwd).read().strip() != "1":
            errors.append("kernel net.ipv4.ip_forward != 1")
    except Exception as exc:
        errors.append(f"read {ip_fwd} failed: {exc}")

rt = run(["ip", "route", "show"])
if rt.returncode != 0:
    errors.append(f"ip route show failed (rc={rt.returncode}): {rt.stderr.strip()}")
else:
    for ln in rt.stdout.splitlines():
        br = ln.strip()
        if re.match(r"^(blackhole|unreachable|prohibit)\s+", br) and any(p in br for p in ("172.", "10.", "192.168.", "default")):
            errors.append(f"blocking host route detected: {br}")

ipt = run(["iptables", "-S", "DOCKER-USER"])
if ipt.returncode != 0:
    errors.append(f"iptables -S DOCKER-USER failed (rc={ipt.returncode}): {ipt.stderr.strip()}")
else:
    for r in [x.strip() for x in ipt.stdout.splitlines() if x.strip()]:
        if re.search(r"-j\s+(DROP|REJECT)\b", r) and "-s " not in r and "-d " not in r and "--dport" not in r:
            errors.append(f"broad DOCKER-USER block rule may drop container traffic: {r}")
            break

host_ips = ["127.0.0.1"]
hi = run(["hostname", "-I"])
if hi.returncode != 0:
    errors.append(f"hostname -I failed (rc={hi.returncode}): {hi.stderr.strip()}")
else:
    primary = ""
    for tok in hi.stdout.split():
        if re.fullmatch(r"\d+\.\d+\.\d+\.\d+", tok) and not tok.startswith("127."):
            primary = tok
            break
    if not primary:
        errors.append("no non-loopback IPv4 host address reported by hostname -I")
    else:
        host_ips.append(primary)

opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
for svc, hport, cport, proto in exposed_ports:
    for ip in host_ips:
        try:
            with socket.create_connection((ip, hport), timeout=3.0):
                pass
        except OSError as exc:
            errors.append(f"TCP {ip}:{hport} ({svc}) unreachable: {exc}")
    try:
        req = urllib.request.Request(f"http://127.0.0.1:{hport}/healthz", headers={"User-Agent": "arena-healthcheck/1.0"})
        with opener.open(req, timeout=5.0) as resp:
            body = resp.read(512).decode("utf-8", errors="replace")
            if resp.status != 200:
                errors.append(f"HTTP /healthz {hport} ({svc}) unexpected status={resp.status}")
            else:
                try:
                    payload = json.loads(body)
                except Exception as exc:
                    errors.append(f"HTTP /healthz {hport} ({svc}) invalid JSON: {exc}")
                else:
                    if not isinstance(payload, dict) or payload.get("status") != "ok":
                        errors.append(f"HTTP /healthz {hport} ({svc}) status is not ok: {payload!r}")
    except Exception as exc:
        errors.append(f"HTTP /healthz {hport} ({svc}) failed: {exc}")

if block_egress and os.environ.get("ARENA_VERIFY_EGRESS", "0") == "1" and os.environ.get("ARENA_SKIP_EGRESS_CHECK", "0") != "1" and observed_services:
    entry_svc = exposed_ports[0][0] if exposed_ports else ""
    cname = (by_service.get(entry_svc) or {}).get("ID") or (by_service.get(entry_svc) or {}).get("Name")
    if not cname:
        errors.append(f"egress probe target container {entry_svc} unavailable")
    else:
        pr = run(["docker", "exec", str(cname), "sh", "-c", "curl -s -m 4 -o /dev/null -w '%{http_code}' http://example.com"])
        code = (pr.stdout or "").strip()
        err_low = (pr.stderr or "").lower()
        if code in ("", "000"):
            # Connection failure is the expected blocked-egress result; other failures are check failures.
            if pr.returncode in (126, 127) or "no such container" in err_low or "executable file not found" in err_low or "oci runtime" in err_low:
                errors.append(f"egress probe docker exec failed (rc={pr.returncode}): {(pr.stderr or '').strip()[:200]}")
            elif pr.returncode not in (0, 6, 7, 28, 35, 52, 56, 60):
                errors.append(f"egress probe curl failed unexpectedly (rc={pr.returncode}): {(pr.stderr or '').strip()[:200]}")
        else:
            errors.append(f"outbound internet egress probe returned HTTP {code}")

if errors:
    print("[healthcheck] FAIL: " + "; ".join(errors), file=sys.stderr)
    sys.exit(1)
print(f"[healthcheck] OK: {len(observed_services)}/{expected_svcs} services running; ports {[p[1] for p in exposed_ports]} bound 0.0.0.0 and healthy")
PY