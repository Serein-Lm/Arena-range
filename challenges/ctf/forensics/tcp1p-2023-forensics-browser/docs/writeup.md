# Browser Writeup

## Challenge Information
- **Competition:** TCP1P CTF 2023
- **Challenge:** Browser
- **Category:** Forensic
- **Author:** daffainfo
- **Points:** 500 (dynamic; initial 500, decay 20, minimum 100)
- **Attachment:** `browser_artifact.zip`

## Description
> Maybe some people in this world have tried forensics on Chrome and Mozilla Firefox. What if we try to do forensics on this unknown browser?

We are given a zip containing a browser **profile directory**. The goal is to figure out which browser it belongs to and to extract the hidden flag from the profile artifacts.

## Overview / Key Insight
The "unknown browser" is **Opera GX** — a Chromium-based browser (the flag itself is a leetspeak hint that the solution is "similar to Google Chrome, right"). Because Opera GX is built on Chromium, its user profile uses the **exact same SQLite database layout as Google Chrome**. Therefore all standard Chrome forensic techniques and tools apply directly.

The notable Chromium profile databases present in the archive:

| File | SQLite? | Purpose |
|------|:------:|---------|
| `History` | yes | Browsing history (`urls`, `visits`, `keyword_search_terms`, `downloads`) |
| `Web Data` | yes | Autofill entries, payment info (`autofill`, `autofill_profiles`, `credit_cards`) |
| `Login Data` | yes | Saved logins (`logins`; password column is encrypted) |
| `Bookmarks` | JSON | Bookmarks tree |
| `Local State` | JSON | Profile metadata / encryption key info |
| `Preferences` | JSON | Browser settings |

Because these are ordinary SQLite 3 databases, you can read them with the `sqlite3` CLI, Python's built-in `sqlite3` module, or GUIs like **DB Browser for SQLite** / **Hindsight**. No proprietary tool is required.

## Solution

### Step 1 — Extract the archive
```bash
unzip browser_artifact.zip -d browser_profile
cd browser_profile
ls
```
You will see the Chromium-style profile files (`History`, `Web Data`, `Login Data`, `Bookmarks`, `Local State`, `Preferences`, etc.), confirming a Chromium-based browser.

### Step 2 — Find the target URL inside the `History` database
`History` is a SQLite database. Query the `urls` table to list every visited link and look for interesting destinations (a pastebin, in this case):

```python
import sqlite3
conn = sqlite3.connect('History')
c = conn.cursor()
c.execute("SELECT url, title, visit_count FROM urls ORDER BY last_visit_time")
for url, title, vc in c.fetchall():
    print(f"{vc}  {url}  |  {title}")
conn.close()
```

Among the many entries (Google searches, YouTube, MyAnimeList, GitHub, Medium, Hacktoberfest...) the two relevant rows are:

```
2  https://pastebin.com/         | Pastebin.com - #1 paste tool since 2002!
2  https://pastebin.com/xXmLk3zM | Some Random Note - Pastebin.com
```

So the target is a **password-protected pastebin** at `https://pastebin.com/xXmLk3zM` titled **"Some Random Note"**. Opening it in a browser shows an `Enter password` / `Unlock The Paste` form — we need the password.

(Tip: the `keyword_search_terms` table also lists what the user searched for, which can give context, but the paste URL itself is what matters.)

### Step 3 — Recover the unlock password from the `Web Data` database (autofill table)
Opera/Chrome stores form **autofill** values in the `autofill` table of the `Web Data` SQLite database — including values the user typed into (auto-filled) form fields. Importantly, these values are stored **in plaintext** (unlike the `Login Data` `password_value` column, which is encrypted):

```python
import sqlite3
conn = sqlite3.connect('Web Data')
c = conn.cursor()
c.execute("SELECT name, value FROM autofill")
for name, value in c.fetchall():
    print(f"{name} = {value}")
conn.close()
```

Output:
```
PostForm[password] = q5CBSzsEFe
PostForm[name]      = Some Random Note
name                = Simidra Patel
```

The row with field name `PostForm[password]` holds the value `q5CBSzsEFe`. This is exactly the password that was autofilled into the pastebin's unlock form, and the matching `PostForm[name] = Some Random Note` confirms it belongs to the paste we found in Step 2.

### Step 4 — Unlock the pastebin and read the flag
Open `https://pastebin.com/xXmLk3zM` in any web browser, type the password `q5CBSzsEFe` into the `Enter password` box, and click **Unlock The Paste**. The unlocked paste body reveals the flag in the format `TCP1P{***REDACTED***}`:

```
***REDACTED***
```

Submit that value to the flag checker.

### Step 4 (alternative) — Unlock programmatically with `curl` (no GUI needed)
Pastebin's unlock form `POST`s to the paste URL and requires a CSRF token plus a session cookie. You can do it from the shell:

```bash
# 1. Fetch the page, save session cookie, and extract the CSRF token
curl -sL -c cookies.txt "https://pastebin.com/xXmLk3zM" \
  | grep -oP 'csrf-token" content="\K[^"]+' > csrf.txt

# 2. POST the password together with the CSRF token and is_burn=1
curl -sL -b cookies.txt -c cookies.txt -X POST "https://pastebin.com/xXmLk3zM" \
  --data-urlencode "_csrf-frontend=$(cat csrf.txt)" \
  --data-urlencode "is_burn=1" \
  --data-urlencode "PostPasswordVerificationForm[password]=q5CBSzsEFe" \
  | grep -oP 'TCP1P\{[^}]*\}'   # prints the flag
```

The response HTML contains the paste contents inside a `<div class="de1">` element. The grep extracts the flag.

## Solution Summary
1. Recognize **Opera GX** as a Chromium-based browser → use standard Chrome forensics.
2. `History` → `urls` table → find the locked pastebin URL `https://pastebin.com/xXmLk3zM` ("Some Random Note").
3. `Web Data` → `autofill` table → recover the plaintext unlock password `q5CBSzsEFe` (field `PostForm[password]`).
4. Unlock the pastebin with that password to obtain the flag `TCP1P{***REDACTED***}`.

## Key Techniques
- **Chromium profile forensics** — Opera GX / Opera / Edge / Brave / Vivaldi all share Chrome's SQLite profile schema, so Chrome forensic tooling works on them.
- **SQLite database parsing** with `sqlite3` / Python `sqlite3`.
- **Autofill artifact analysis** — form-fill values (including pasted passwords) are stored in plaintext in the `autofill` table of `Web Data`, making them easier to recover than the encrypted `Login Data`.
- **Password-protected pastebin unlocking** via CSRF-token POST.

## Tools Used
- `unzip`
- `sqlite3` (CLI) **or** Python `sqlite3` module
- A web browser (or `curl`) to unlock the pastebin
- Optional GUI helpers: DB Browser for SQLite, Hindsight (Chrome forensic parser)