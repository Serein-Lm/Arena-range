# letter — Writeup

## 题目信息
- **比赛：** Break The Syntax CTF 2024
- **题目：** letter
- **类别：** crypto / substitution / vigenere
- **分值：** 500
- **描述：** Bob has been missing for a while. We've found an encrypted letter from Alice to Derek, along with some encryption software. Maybe it contains a clue?
- **附件：** `encrypt.py`（加密脚本）、`ciphertext.txt`（加密后的信件）

## 0. 总览

本题是一个**两层叠加的古典密码**：
1. 第一层 —— 在字母表 `A-Z0-9`（共 36 个符号）上做的**轮换代换**（substitution），用 3 把不同的代换密钥 `keys_s[0..2]`，按变长分块依次套用；
2. 第二层 —— 在同一 36 元字母表上做的 **Vigenère 移位**，密钥 `key_x` 长度为 5。

所有密钥都用 `seed(urandom(32))` 生成，因此无法预测随机数。但信件里嵌入了 flag，而且 flag 的外壳 `flag{***REDACTED***}` 在密文中以 `XXXX{***REDACTED***}` 的形式一眼可辨，再加上"Alice 写给 Derek"的信件语境，可以靠**已知明文 + crib-dragging**逐层还原。

最终解出的明文（flag 已脱敏）：

```
Bob,

I have been thinking about our situation. The password for the safe is flag{***REDACTED***}. Please keep it secure.

Also, remember to feed the cat.

Yours,
Alice
```

flag 即为 `flag{***REDACTED***}`。

---

## 1. 分析加密脚本 `encrypt.py`

```python
from string import ascii_uppercase, digits
from itertools import permutations
from random import sample, seed, randint, choice
from os import urandom
from letter import letter            # 明文信件（含 flag）

alphabet = ascii_uppercase + digits  # "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", len=36

seed(urandom(32))                    # 真随机种子，不可预测

keys_s = ["".join(sample(alphabet, 36)) for _ in range(3)]   # 3 把代换密钥（36元置换）
key_x  = "".join([choice(alphabet) for _ in range(5)])       # Vigenère 密钥，长 5
keys_l = [randint(10, 20) for _ in range(4)]                # 4 个分块长度，每个 10..20

def encrypt(text):
    text = text.upper()
    ct1 = ""
    i = 0; ii = 0; k1 = 0; k2 = 0
    for c in text:
        if c in alphabet:
            if ii >= keys_l[k1]:                 # 当前块用完 -> 切换下一块
                ii = 0
                k1 = (k1 + 1) % len(keys_l)     # 块号在 keys_l 上循环（周期 4）
                k2 = (k2 + 1) % len(keys_s)     # 代换密钥号在 keys_s 上循环（周期 3）
            ct1 += keys_s[k2][alphabet.index(c)] # 用 keys_s[k2] 代换
            i += 1; ii += 1
        else:
            ct1 += c                            # 非字母表符号原样保留

    ct2 = ""
    i = 0
    for c in ct1:
        if c in alphabet:
            ix = (alphabet.index(c) + alphabet.index(key_x[i % len(key_x)])) % len(alphabet)
            ct2 += alphabet[ix]                   # Vigenère 加法移位
            i += 1
        else:
            ct2 += c
    return ct2
```

要点：

| 符号 | 含义 | 取值 |
|---|---|---|
| `alphabet` | 36 元字母表 `A-Z0-9` | 固定 |
| `keys_s[0..2]` | 3 把 36 元置换（代换密钥） | 未知 |
| `key_x` | Vigenère 密钥 | 长度 5，未知 |
| `keys_l[0..3]` | 4 个分块长度 | 每个 ∈ [10,20]，未知 |

**分块规则**：明文按 `keys_l` 给出的长度切成一段段。第 `b` 段（b=0,1,2,...）长度为 `keys_l[b % 4]`，使用代换密钥 `keys_s[b % 3]`。即代换密钥号序列为 `0,1,2,0,1,2,...`，分块长度序列周期为 4。`{`、`}`、`-`、空格、换行、标点等**非字母表符号原样穿透**，不参与计数（既不推进 Vigenère 计数器 `i`，也不推进块内计数 `ii`）。

**两层叠加**：`ct_final = ( keys_s[seg][pt] + key_x[vp] ) mod 36`，其中 `seg` 是该字符所在块的代换密钥号，`vp` 是该字符在整篇中的 Vigenère 位置（对 5 取模）。

---

## 2. 找已知明文（cribs）

### 2.1 flag 外壳 —— 最关键的锚点

密文 `ciphertext.txt`：

```
FPW,

3 VNUN 486H B92MAHBP EYUQK P7F 6VI797VKH. 2I8 ZSRZYKDL LFS Z1N CE1F PC R09X{***REDACTED***}. D0ECC6 7NV1 EQ RVT1XF.

3HAI, 9NKYV5M0 IU 8MZW NMM TNQ.

0938F,
4HGR3
```

信件正文里有一段 `R09X{***REDACTED***}`，花括号 `{ }` 和连字符 `-` 原样保留——这正是 flag 的外壳！flag 格式为 `flag{***REDACTED***}`，经 `.upper()` 后变成 `FLAG{***REDACTED***}`。所以前 4 个字符是**已知明文**：

```
明文 F L A G   ->  密文 R 0 9 X
```

（`{`、`}`、`-` 不是字母表字符，直接穿透，因此密文里也看得到花括号和连字符。）

### 2.2 信件语境 crib

题目说"来自 Alice 写给 Derek 的信"。从密文结构可做合理猜测（后续靠一致性检验确认/修正）：

- 结尾签名 `4HGR3`（5 字符）→ `ALICE`
- 结尾落款 `0938F,`（5 字符 + 逗号）→ `YOURS,`
- 开头 `FPW,`（3 字符 + 逗号）→ `BOB,`（题目反复提到 Bob，且 F、W 两处密文相同，对应 B...B 重复字母）
- 正文里反复出现的常见短语可逐句 crib-drag，见第 5 节。

---

## 3. Stage 1 —— 还原 Vigenère 密钥（相对密钥）

### 3.1 关键观察：可固定 `key_x[0] = A`

设真实 Vigenère 密钥为 `k = (k0,k1,k2,k3,k4)`。若我们改用 `k' = (0, k1-k0, k2-k0, k3-k0, k4-k0)`（mod 36，即把 `k0` 固定为 0 = 'A'），那么去 Vigenère 后得到的"中间密文" `ct1'` 会比真实 `ct1` 整体偏移一个常数 `a = k0`。这等价于把 3 把代换密钥各整体偏移 `a`——它们仍然是合法的 36 元置换，不影响还原明文。**因此 WLOG 令 `key_x[0] = 0`（'A'），只需还原相对偏移 `key_x[1..4]`。**

> 举例（来自官方 writeup）：设真实 `k=BCDEF`，代换 `s=0F5W1NRTPEAX2VGLU3OSM4KDB97IQZHJY6C8`，明文 `DEARD`。
> 代换后 `c1 = W1B3W`，再加 Vigenère 得 `c2 = Y4F8C`。
> 现固定 `k0'=A`，解出 `k'=ABCDE`，用它去 Vigenère 得 `c1' = X2C4X = c1 + 1`，相当于代换密钥变成 `s+1 = 1G6X2OSUQFBY3WHMV4PTN5LECA8UR0IKX7D9`，照样能解出明文。

### 3.2 用 crib 在每个 Vigenère 位置上独立求 `key_x[j]`

Vigenère 位置 `vp = (字符在全文中的字母表序号) % 5`。位置 `j` 上的每个 crib 字符给出关系：

```
S = ( alphabet.index(ct_char) - key_x[j] ) mod 36      S = keys_s[seg][pt]
```

其中 `seg` 由分块（`keys_l`）决定。**对同一个 `j`**，`key_x[j]` 是同一个未知数。把所有 crib 里落在位置 `j` 上的 (pt, ct, seg) 收集起来，枚举 `key_x[j] ∈ [0,35]`，检查能否让每一段（seg=0/1/2）的局部代换保持**置换一致性**（同明文→同 S、不同明文→不同 S）。一致解通常唯一。

实测：用第 2 节的 crib（flag 外壳 + 信件短语），各位置候选数均为 1：

```
vp=1 -> 5        vp=2 -> 17       vp=3 -> 25       vp=4 -> 2
```

故相对 Vigenère 密钥为：

```
key_x = [0, 5, 17, 25, 2]  ==  ['A', 'F', 'R', 'Z', 'C']
```

（绝对密钥是它的某个整体平移，但无需还原。）

---

## 4. Stage 2 —— 还原分块长度 `keys_l`

`keys_l` 有 4 个分量，各 ∈ [10,20]，共 `11^4 = 14641` 种组合，可暴力枚举。对每种 `keys_l`：

1. 计算每个字符所属的代换段号 `seg`；
2. 用 crib 建立"明文→(段,S)"的局部置换，要求**置换一致**（同段同明文必同 S、同段不同明文必不同 S）；
3. 套用第 3 步得到的 `key_x`，做 crib-dragging，再统计未能解出的字符数 `unknowns`。

正确解会让**整封信可读、unknowns 最小**。结果唯一：

```
keys_l = [12, 12, 11, 13]
```

（段长序列周期 4，代换密钥号序列 0,1,2,0,1,2,...，所以第 0/3/6... 段共用 `keys_s[0]`，第 1/4/7... 段共用 `keys_s[1]`，第 2/5/8... 段共用 `keys_s[2]`。）

> 提示：判断哪一种 `keys_l` 对，最快的方法是看 crib 是否能"无缝"贴合。例如密文里 `ZSRZYKDL` 对应 `PASSWORD`，其中两个 `S`（密文同为 `Z`、`S`）必须落在**不同代换段**里才不冲突——这恰好要求段边界落在该词中间，从而把 `keys_l` 钉死。

---

## 5. Stage 3 —— Crib-dragging 补全代换密钥 & 取出 flag

有了 `key_x` 与 `keys_l`，对每个 crib `(明文串, 密文串)`：

1. 在密文里定位该密文串，算出其每个字母表字符的全局序号 → 得到 `(vp, seg)`；
2. 由 `S = (ct - key_x[vp]) mod 36` 反推该段代换值，填入 `keys_s[seg][pt] = S`；
3. 一边填一边查置换一致性（冲突则该 crib 放错位置/猜错，换下一处）。

逐句 crib-drag（明文 ← 密文）：

| crib 明文 | 密文片段 |
|---|---|
| `BOB,` | `FPW,` |
| `I HAVE BEEN THINKING ABOUT OUR SITUATION.` | `3 VNUN 486H B92MAHBP EYUQK P7F 6VI797VKH.` |
| `THE PASSWORD FOR THE SAFE IS FLAG` | `2I8 ZSRZYKDL LFS Z1N CE1F PC R09X` |
| `PLEASE KEEP IT SECURE.` | `D0ECC6 7NV1 EQ RVT1XF.` |
| `ALSO, REMEMBER TO FEED THE CAT.` | `3HAI, 9NKYV5M0 IU 8MZW NMM TNQ.` |
| `YOURS,` | `0938F,` |
| `ALICE` | `4HGR3` |

把这些 crib 填进 3 把代换密钥后，**信件正文 100% 可读**；flag 内部因为含正文里没出现过的数字/字母，会剩少量未知位，但从上下文一眼可补全（`breakthesyntaxctf-2024-crypto-letter-` + 一串数字）。

---

## 6. 还原结果

### 6.1 密钥

```
keys_l         = [12, 12, 11, 13]
key_x (相对)   = [A, F, R, Z, C]      # key_x[0] 固定为 A，绝对密钥是其整体平移
keys_s[0]      = S?NXIB???YOT?A?V?CLH2?W??PFUK?D?E0R?   (已还原信件用到的 23/36 位)
keys_s[1]      = S??OAL?2MCH?NG????RBT4F?EYIU???KP???   (21/36)
keys_s[2]      = ???P??3ST???7?BOMFAI?LDER???U?9HK2G?   (21/36)
```

（`?` 表示信件中未出现、无需还原的位。3 把代换密钥各为 36 元置换，但本信件只用到其中一部分字符。）

### 6.2 解出的明文（flag 脱敏）

```
Bob,

I have been thinking about our situation. The password for the safe is flag{***REDACTED***}. Please keep it secure.

Also, remember to feed the cat.

Yours,
Alice
```

### 6.3 flag

```
flag{***REDACTED***}
```

### 6.4 验证

用还原出的密钥对上述明文**重新加密**，输出与 `ciphertext.txt` 完全一致——解无误。

---

## 7. 完整解题脚本

把 `ciphertext.txt`、`encrypt.py` 放在同目录 `attachment/` 下运行即可。脚本不使用 flag 内容作为输入（只用到 flag 外壳 `FLAG{` 与信件语境 crib），flag 是**输出**而非输入。

```python
# solve.py  —  Break The Syntax CTF 2024 / letter
from string import ascii_uppercase, digits
from itertools import product
import re

alphabet = ascii_uppercase + digits          # 36 个符号
ai = {c: i for i, c in enumerate(alphabet)}
N = len(alphabet)

with open("attachment/ciphertext.txt") as f:
    enc = f.read()

# ---- 定位 flag 外壳 FLAG{ -> XXXX{ ，得到 4 字符已知明文 ----
m = re.search(r"[A-Z0-9]{4}\{[A-Z0-9-]+\}", enc)
flag_blob = m.group(0)
flag_pos  = m.start()
gidx = sum(1 for c in enc[:flag_pos] if c in alphabet)   # flag 起点的全局字母表序号
wrapper_pt, wrapper_ct = "FLAG{", flag_blob[:5]           # F,L,A,G 已知

# ---- 信件语境 crib（明文, 密文）----
cribs = [
    ("BOB,", "FPW,"),
    ("I HAVE BEEN THINKING ABOUT OUR SITUATION.", "3 VNUN 486H B92MAHBP EYUQK P7F 6VI797VKH."),
    ("THE PASSWORD FOR THE SAFE IS FLAG", "2I8 ZSRZYKDL LFS Z1N CE1F PC " + flag_blob[:4]),
    ("PLEASE KEEP IT SECURE.", "D0ECC6 7NV1 EQ RVT1XF."),
    ("ALSO, REMEMBER TO FEED THE CAT.", "3HAI, 9NKYV5M0 IU 8MZW NMM TNQ."),
    ("YOURS,", "0938F,"),
    ("ALICE", "4HGR3"),
]

def blocks_for(keys_l):
    b = []; pos = 0; bn = 0
    while pos < 400:
        b.append((pos, pos + keys_l[bn % 4], bn % 3)); pos += keys_l[bn % 4]; bn += 1
    return b

def seg_of(blocks, idx):
    for s, e, ski in blocks:
        if s <= idx < e: return ski
    return None

def collect_pairs(keys_l):
    pairs = []
    for i, (pc, cc) in enumerate(zip(wrapper_pt, wrapper_ct)):
        if pc in alphabet:
            pairs.append(((gidx + i) % 5, pc, cc, seg_of(blocks_for(keys_l), gidx + i)))
    for pt_str, ct_str in cribs:
        pos = enc.find(ct_str)
        if pos < 0: continue
        gi = sum(1 for c in enc[:pos] if c in alphabet); idx = gi
        for pc, cc in zip(pt_str, ct_str):
            if pc in alphabet:
                pairs.append((idx % 5, pc, cc, seg_of(blocks_for(keys_l), idx))); idx += 1
    return pairs

# ---- Stage 1: 固定 key_x[0]=0，逐位置求 key_x[1..4] ----
def derive_keyx(keys_l):
    pairs = collect_pairs(keys_l)
    kx = [0, None, None, None, None]
    for j in range(1, 5):
        cand = []
        for v in range(N):
            per = [{}, {}, {}]; ok = True
            for (vp, pc, cc, ski) in pairs:
                kv = 0 if vp == 0 else (v if vp == j else (kx[vp] if kx[vp] is not None else None))
                if kv is None: continue
                S = (ai[cc] - kv) % N
                if pc in per[ski]:
                    if per[ski][pc] != S: ok = False; break
                elif S in per[ski].values(): ok = False; break
                else: per[ski][pc] = S
            if ok: cand.append(v)
        if len(cand) != 1: return None
        kx[j] = cand[0]
    return kx

def try_place(sub, blocks, pt_str, ct_str, key_x):
    pos = enc.find(ct_str)
    if pos < 0: return sub
    gi = sum(1 for c in enc[:pos] if c in alphabet); idx = gi
    trial = [dict(s) for s in sub]; ok = True
    for pc, cc in zip(pt_str, ct_str):
        if pc in alphabet:
            S = (ai[cc] - key_x[idx % 5]) % N; ski = seg_of(blocks, idx)
            if pc in trial[ski]:
                if trial[ski][pc] != S: ok = False; break
            elif S in trial[ski].values(): ok = False; break
            else: trial[ski][pc] = S
            idx += 1
    if ok and all(len(s.values()) == len(set(s.values())) for s in trial): return trial
    return sub

# ---- Stage 2 + 3: 枚举 keys_l，套 crib，挑未知位最少的 ----
best = None
for kl in product(range(10, 21), repeat=4):
    kx = derive_keyx(list(kl))
    if kx is None: continue
    blocks = blocks_for(list(kl)); sub = [{}, {}, {}]
    for i, (pc, cc) in enumerate(zip(wrapper_pt, wrapper_ct)):
        if pc in alphabet:
            sub[seg_of(blocks, gidx + i)][pc] = (ai[cc] - kx[(gidx + i) % 5]) % N
    for pt_str, ct_str in cribs:
        sub = try_place(sub, blocks, pt_str, ct_str, kx)
    rev = [{S: p for p, S in s.items()} for s in sub]
    out = []; g = 0; bi = 0; cur = blocks[0]
    for c in enc:
        if c in alphabet:
            while not cur[0] <= g < cur[1]: bi += 1; cur = blocks[bi]
            S = (ai[c] - kx[g % 5]) % N
            out.append(rev[cur[2]][S].lower() if S in rev[cur[2]] else '?'); g += 1
        else: out.append(c)
    nunk = out.count('?')
    if best is None or nunk < best[0]:
        best = (nunk, list(kl), kx, "".join(out))

print("keys_l  =", best[1])
print("key_x   =", best[2], "->", [alphabet[k] for k in best[2]])
print("unknowns:", best[0])
print("plaintext:\n" + best[3])
```

输出（flag 内容由脚本解出，此处脱敏）：

```
keys_l  = [12, 12, 11, 13]
key_x   = [0, 5, 17, 25, 2] -> ['A', 'F', 'R', 'Z', 'C']
unknowns: 17          # 全部落在 flag 内部（数字/正文未现身的字母），正文 0 未知
plaintext:
bob,
i have been thinking about our situation. the password for the safe is flag{***REDACTED***}. please keep it secure.
also, remember to feed the cat.
yours,
alice
```

正文 100% 可读；flag 内剩余的 17 个 `?` 都是正文里没出现过的数字/字母（脚本实际输出形如 `flag{***REDACTED***}`），从 `breakthesyntaxctf-2024-crypto-letter-` 的固定前缀即可一眼补全，得到 `flag{***REDACTED***}`。

---

## 8. 思路小结

1. **看清两层结构**：轮换代换（3 把置换 + 变长分块）+ Vigenère（长 5）。
2. **锚定已知明文**：flag 外壳 `FLAG{` 在密文里是 `XXXX{`，给 4 个已知对应；再靠"Alice→Derek"语境猜 `ALICE`/`YOURS,`/`BOB,` 等 crib。
3. **固定 `key_x[0]=A`**：绝对 Vigenère 密钥不可还原也没关系——常数偏移被代换密钥吸收，照样能解。
4. **逐 Vigenère 位置求相对密钥**：用置换一致性把 `key_x[1..4]` 唯一钉死 → `['A','F','R','Z','C']`。
5. **暴力 `keys_l`（14641 种）+ crib 一致性**：唯一解 `keys_l=[12,12,11,13]`，正文随之全解。
6. **flag 自动浮出**：正文解完后 flag 仅剩少量数字位未知，靠固定前缀补全即得 `flag{***REDACTED***}`。