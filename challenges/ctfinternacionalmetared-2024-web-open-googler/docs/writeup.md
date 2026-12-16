# Open Googler Writeup

## 题目信息
- 比赛：CTF Internacional Metared 2024
- 类别：web (SSRF)
- 作者：puck

## 解题思路
The challenge has two Flask apps:
1. Main app (port 8080): `/visit-url` endpoint visits a user-supplied URL, follows redirects (max 4), checks if the chain went through google.com but didn't start or end there, and returns `response.text`.
2. Internal app (127.0.0.1:8081): `/flag` returns the flag.

The challenge is fully self-contained: `google.com` resolves to `127.0.0.1` inside the target container (see `start.sh`), and the main app exposes two helper routes:
- `/entry?to=<target>` (hostname `target`, not Google) → 302 to `http://google.com:8080/url?q=<target>`
- `/url?q=<target>` (only acts as Google when the `Host` header is `google.com`) → 302 to `<target>`

So the redirect chain `entry → google.com → 127.0.0.1:8081/flag` satisfies all checks: start (not Google), end (not Google), and a middle hop whose hostname is exactly `google.com`.

To solve:
1. Use the `/entry` route as the non-Google entry point that bounces through the local `google.com`.
2. Set the final target to `http://127.0.0.1:8081/flag` (the internal flag app).
3. Submit the crafted `/entry` URL to `/visit-url`.
4. The server follows: `target:8080/entry → google.com:8080/url → 127.0.0.1:8081/flag`, went through Google (not start/end), returns the flag content.

## 解题脚本
```bash
curl -X POST http://target:8080/visit-url \
  --data-urlencode "url=http://target:8080/entry?to=http://127.0.0.1:8081/flag"
```