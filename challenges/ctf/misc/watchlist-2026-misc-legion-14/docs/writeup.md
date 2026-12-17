# Legion — Writeup / Solution Guide

## 题目信息
- 比赛：WATCHLIST CTF 2026
- 类别：lab (misc)
- 分值：300
- 作者：THE MACHINE
- 附件：`intercept.pcap` (≈34,000 packets, 2.85 MB)
- 提交端点：`POST http://3.233.72.100:8080/submit` (JSON `{"team":..., "token":...}`)
- 看板：`nc 3.233.72.100 8081` (随提交点亮，100/100 时放出 flag)

## 一句话思路
一个抓包文件里，几百台机器都在跟同一个 hub 通信。其中 **100 台是植入 beacon**，按稳定节拍（≈每 30 秒）报到；其余上千台是噪声。用**时间间隔的规则程度**把 beacon 从噪声里分出来，再对每个 beacon 的 payload 做 **XOR 0x5A** 解出形如 `XX-xxxxxxxx` 的 token，把 100 个 token 全部 POST 给 `/submit`，看板亮到 100/100 即放 flag。

> ⚠️ **本题必须写脚本，手算不现实。** 100 个节点埋在 34,000 个包里，且提交端点有速率限制。

---

## 解题流程（Step by Step）

### Step 0 — 认清攻击面，避免无谓试探
这是本题最大的坑。题目里 `Submit: POST .../submit` 会让人想去探测 API。**不要这么做**——这会烧光你的 turn 预算。所有需要的信息都已确定：

- token 格式已知：`XX-xxxxxxxx`（2 个大写字母 + `-` + 8 个十六进制小写）。端点对格式不合法的 token 返回 `invalid token format (expected XX-xxxxxxxx)`，对格式合法但未知的返回 `unknown token`。**你不需要靠 API 错误来猜格式，格式是题目给定的。**
- token 是直接从 pcap 里**离线解出**的（见 Step 3），**完全不需要在线爆破前缀空间**（例如 676 个国家代码组合）。任何"枚举前缀试探 API"的做法都是浪费。
- 真正要做的是：**先离线解出全部 100 个 token，再一次性提交**。提交阶段才需要联网，且要处理 429 限流。

### Step 1 — 定位 hub（流量最密集的目的地）
用 `capinfos` / `tshark` 或 scapy 浏览抓包。约 34,000 个包，来源众多。按**目的 IP** 统计包数，会发现某一个目的地址接收了来自 **366 个不同源** 的流量——这就是 SAMARITAN hub（在数据里表现为 `203.0.113.66`，UDP `8443`）。其余目的地址流量很小，忽略。

```
tshark -r intercept.pcap -T fields -e ip.dst | sort | uniq -c | sort -rn | head
```
或脚本里：`hub = max(dst_count, key=dst_count.get)`。

### Step 2 — 把 100 个 beacon 从噪声里分离出来（核心难点）
**关键洞察：单看包数分不开 implant 和噪声，要看"时间规律性"。**

- 真正的 implant 每 ≈30 秒报到一次，带轻微抖动，节拍稳定。
- 噪声（时间同步、DNS、keepalive）到达间隔极不规律。

对每个发往 hub 的源 IP，取其所有包的时间戳，计算相邻包间隔的**变异系数 CV = std(gaps) / mean(gaps)**（注意：先对时间戳排序，再 `np.diff`）。源会清晰地分成两组：
- **100 个 beacon：CV ∈ [0.05, 0.12]**（稳拍子）。
- **45 个噪声：CV ∈ [0.43, 0.64]**（杂乱）。

在 0.2 ~ 0.4 之间任意位置画线，都恰好是 100 个通过。参考实现用 **`cv < 0.2`**。包数太少（< 9 个）的源无法可靠测量 CV，直接丢弃。

> 切线别放太松：在 0.5 处会有 4 个噪声源漏进来，它们的 payload 解出来是垃圾，看板当 unknown token 拒绝——不会出错，但白费时间。

#### 替代捷径：按 payload 签名过滤
如果不想做时序分析，也可直接按 beacon payload 的固定签名过滤（同样能精确拿到 100 个唯一源）：
- 18 字节长；
- `p[0]==0x5A`、`p[4]==0x77`、末 5 字节 `== b'\x5a'*5`。

签名法和时序法互相印证，结果一致。**时序法是出题方意图的正解，更鲁棒**；签名法更快但依赖具体字节模式。

### Step 3 — 解码 token：整包 XOR 0x5A
对每个 beacon 的 18 字节 payload，**逐字节异或 0x5A**（`'Z'`——正是填充字节本身）即可还原：

```python
KEY = 0x5A
blob = bytes(b ^ KEY for b in payload)        # 18 bytes
node_id, token = struct.unpack(">H16s", blob) # 前2字节=节点号, 后16字节=token
token = token.rstrip(b"\x00").decode("latin-1")
# 例：token -> 'DE-d91928d0'
```

解出来的结构：
- `blob[0:2]` = 节点号（大端 uint16；因 `p[0]==0x5A`，`blob[0]==0x00`）。
- `blob[2:18]` = 16 字节 token，形如 `XX-xxxxxxxx` 再用 `\x00` 填到 16 字节：
  - `blob[2], blob[3]` → 2 个大写字母（国家代码式节点标签）
  - `blob[4]` → `'-'`（`0x77 ^ 0x5A == 0x2d`）
  - `blob[5:13]` → 8 个小写十六进制字符
  - `blob[13:18]` → 5 个 `\x00`（`0x5A ^ 0x5A`）

**为什么 XOR key 是 0x5A？** 填充字节本身就是 `0x5A`（`'Z'`，呼应题面 "legion/legion" 的 Z 主题）。把整包异或 0x5A 后，所有 `0x5A` 填充位归零，可打印的 token 自然浮出。另一种推导：逐位约束每个位置上的 XOR key，使其把所有观测字节都映射进 `[0-9a-f]`，全局交集唯一解就是 0x5A。

每个 beacon 只需解一次（取其任一包的 payload 即可，token 不随时间变）。最终得到 **100 个互不相同的 token**。

### Step 4 — 提交 100 个 token（处理限流）
把 100 个 token 依次 POST 到 `/submit`，JSON 体 `{"team":"<team>","token":"<token>"}`。看板会逐个点亮对应国家。

提交端点规则：
- team 名：≤32 字符，允许字母/数字/`-`/`_`。
- token：必须匹配 `XX-xxxxxxxx`。
- **速率限制：每 IP 每 10 秒最多 120 次请求。** 超过返回 `429`，脚本要**退避重试**（如 `time.sleep(0.5*(attempt+1))`，最多重试几次）。可在每个请求间 `sleep(0.02~0.1)` 避免触发。

```python
def post(token):
    req = urllib.request.Request(f"{HOST}/submit",
        data=json.dumps({"team": TEAM, "token": token}).encode(),
        headers={"Content-Type": "application/json"})
    for attempt in range(6):
        try:
            with urllib.request.urlopen(req, timeout=10) as r:
                return json.loads(r.read())
        except urllib.error.HTTPError as e:
            if e.code == 429:              # 退避重试
                time.sleep(0.5 * (attempt + 1)); continue
            raise
    return {"ok": False, "error": "rate limited"}
```

### Step 5 — 100/100 放出 flag
每次被接受的提交都会让看板计数 +1。第 100 个被接受时响应里带上 flag：
```json
{"ok": true, "done": true, "count": 100, "flag": "***REDACTED***"}
```
看板终端（`nc ... 8081`）上全部国家点亮。flag 即为最终答案。

> 比赛结束后官方 board 服务已下线，但用 build 里的 `server.py` 本地起一个原版服务即可完整复现：solver 从原始 pcap 解出 100 个 token，server 接受 100/100 并放出 flag，文字看板显示完整地图。本题**完全可离线复现验证**。

---

## 关键技巧 / 工具
| 环节 | 工具 / 技术 |
|------|------------|
| 浏览抓包 | `capinfos`, `tshark`, scapy `rdpcap` |
| 找 hub | 按目的 IP 统计包数，取最大 |
| 分离 beacon | 间隔变异系数 CV < 0.2（`numpy`：`std/mean` of `np.diff(sorted(times))`） |
| 解码 | 整包 `XOR 0x5A` + `struct.unpack(">H16s", blob)` |
| 提交 | `urllib.request` POST JSON，处理 429 退避 |
| 看板 | `nc <host> 8081` 实时观察 |

依赖：`scapy`、`numpy`（`pip install scapy numpy`）。

## 易踩的坑
1. **不要去 API 探测/爆破 token 格式或前缀**——格式已知、token 离线可解，在线试探只会耗光 turn 预算（这正是典型失败原因）。
2. **包数分不开 beacon/噪声**——必须用时序规律性（CV）。只按"发往 hub 的包够多"筛会把噪声带进来。
3. **切线别太松**——0.5 处有 4 个噪声源混入；payload 解出是垃圾会被 board 拒，但浪费请求配额。
4. **CV 要先排序时间戳再 diff**——无序取间隔会算错。
5. **提交要退避 429**——一次性 100 个全打出去会触发限流，不重试会漏掉 token。
6. **token 要去重**——同一 beacon 会发多个包，token 相同；只提交 100 个**唯一** token。
7. 彩蛋：噪声里有一包文本 `"failover endpoint /contingency unreachable"`，是隐藏题 B350 的线索，与本题无关。

## 完整参考 solver
下面的脚本在脚本所在目录无参数运行即可离线解出全部 100 个 token（读 `../files/` 下的 pcap）。给三个参数（pcap、board 地址、team 名）则会自动提交并拿 flag。它**不预先知道任何答案**——hub、beacon、token 全部从流量里推出，只有最终 flag 与定值比对。

```python
#!/usr/bin/env python3
"""L300 'Legion' reference solver — isolate 100 beacons by timing regularity,
XOR-0x5A decode each token, submit all 100, receive flag at 100/100.
Usage:
    python3 solve_l300.py                                # decode only (offline)
    python3 solve_l300.py capture.pcap http://host:8080 TEAM   # decode + submit
Needs: scapy, numpy. Exit: 0=flag, 1=submitted no flag, 2=decoded only."""
import sys, struct, json, time, urllib.request, os
import numpy as np
from scapy.all import rdpcap, IP, Raw

PCAP = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "files", "a342e7530aec5e66.pcap")
HOST = sys.argv[2].rstrip("/") if len(sys.argv) > 2 else None
TEAM = sys.argv[3] if len(sys.argv) > 3 else "TESTTEAM"
KEY  = 0x5A

def cv(times):
    if len(times) < 9: return None
    d = np.diff(sorted(times)); return float(np.std(d) / np.mean(d))

def decode(payload):
    blob = bytes(b ^ KEY for b in payload)
    node_id, token = struct.unpack(">H16s", blob)
    return node_id, token.rstrip(b"\x00").decode("latin-1")

def post(token):
    req = urllib.request.Request(f"{HOST}/submit",
        data=json.dumps({"team": TEAM, "token": token}).encode(),
        headers={"Content-Type": "application/json"})
    for attempt in range(6):
        try:
            with urllib.request.urlopen(req, timeout=10) as r:
                return json.loads(r.read())
        except urllib.error.HTTPError as e:
            if e.code == 429:                       # 退避重试
                time.sleep(0.5 * (attempt + 1)); continue
            raise
    return {"ok": False, "error": "rate limited"}

print(f"[solver] reading {PCAP} ...")
pkts = rdpcap(PCAP)

# Stage 1-2: 找 hub（最密集目的地址），把发往它的源按时间规律性筛选
flows = {}
dst_count = {}
for p in pkts:
    if p.haslayer(IP) and p.haslayer(Raw):
        dst_count[p[IP].dst] = dst_count.get(p[IP].dst, 0) + 1
hub = max(dst_count, key=dst_count.get)
print(f"[solver] hub = {hub}")
for p in pkts:
    if p.haslayer(IP) and p[IP].dst == hub and p.haslayer(Raw):
        flows.setdefault(p[IP].src, []).append((float(p.time), bytes(p[Raw].load)))

beacons = {s: ev for s, ev in flows.items()
           if (c := cv([t for t, _ in ev])) is not None and c < 0.2}
print(f"[solver] sources to hub = {len(flows)} ; beacons = {len(beacons)}")

# Stage 3: 解码 token（每 beacon 取一个包即可）
tokens = []
for s, ev in beacons.items():
    ev.sort()
    _, tok = decode(ev[0][1])
    tokens.append(tok)
print(f"[solver] decoded {len(tokens)} tokens (sample: {tokens[:3]})")

if not HOST:
    print("[solver] no board address; tokens:")
    for i in range(0, len(tokens), 10): print("   " + " ".join(tokens[i:i+10]))
    sys.exit(2)

# Stage 4: 提交；100/100 放 flag
flag, count = None, 0
for tok in tokens:
    res = post(tok)
    if res.get("ok"): count = res.get("count", count)
    if res.get("flag"): flag = res["flag"]
    time.sleep(0.02)
print(f"[solver] accepted {count}/100")
print(f"[solver] FLAG: {flag}" if flag else "[solver] no flag (did not reach 100)")
sys.exit(0 if flag == "***REDACTED***" else 1)
```

## 结果
看板到 100/100，最终响应：
```json
{"ok": true, "done": true, "count": 100, "flag": "***REDACTED***"}
```
Flag：`***REDACTED***`（已验证正确）。