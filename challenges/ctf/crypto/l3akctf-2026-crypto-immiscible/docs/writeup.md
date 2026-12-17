# Immiscible Writeup

## 题目信息
- 比赛：L3akCTF 2026
- 类别：crypto
- 分值：68
- 作者：Suvoni

## 题目概述

附件 `crypto_immiscible.tar.gz` 包含两个文件：
- `chal.py` — 加密脚本（生成公钥并用 AES-ECB 加密 flag）
- `public.json` — 公钥数据（target、polynomials、encrypted_flag）

题目描述中"两种液体拒绝混合"暗示 **Oil and Vinegar (UOV)** 签名方案。

## 加密方案分析

`chal.py` 中的核心参数：
```
P = 79      # 素域 GF(79)
V = 4       # 醋变量数 (vinegar, 索引 0-3)
O = 4       # 油变量数 (oil, 索引 4-7)
N = V + O = 8   # 总变量数
M = 9       # 公钥多项式个数
```

每个公钥多项式结构：
```
f_k(x) = const + Σ linear[i]*x[i] + Σ quad[i][j]*x[i]*x[j]
```

关键漏洞在 `make_poly()` 中：二次项仅包含：
- **醋-醋项** (vinegar-vinegar)：`i,j ∈ [0, V)` 即 `i,j ∈ [0,4)`
- **醋-油项** (vinegar-oil)：`i ∈ [0, V), j ∈ [V, N)` 即 `i ∈ [0,4), j ∈ [4,8)`

**不存在油-油项 (oil-oil terms)！** 这是经典 UOV 结构，且未用秘密线性变换 (S, T) 掩盖——攻击者直接知道哪些变量是 oil、哪些是 vinegar。

加密流程：
1. 随机生成 8 维签名 `secret_signature`（各分量 ∈ GF(79)）
2. `target = eval_public(polys, secret_signature)`
3. `key = SHA256(bytes(secret_signature))`，用 AES-ECB 加密 flag

## 漏洞原理

因为没有油-油项，**固定 4 个醋变量后，9 个二次方程全部变为关于 4 个油变量的线性方程组**：

```
f_k(v, o) = [const + Σ lin_v*v_i + Σ q_vv*v_i*v_j]     ← 仅依赖 v 的常数部分
           + Σ [lin_o + Σ q_vo*v_i] * o_j               ← o 的线性系数
```

即 `A(v) · o = b(v)`，其中 `A` 是 9×4 矩阵（各项为 v 的线性函数），`b = target - 常数部分`。

9 个方程 4 个未知数 → 超定系统。用前 4 个方程（Cramer 法则）解出 oil 值，再用剩余 5 个方程验证一致性。

## 解题步骤

### 步骤 1：安装依赖
```bash
pip install numpy pycryptodome
```

### 步骤 2：暴力搜索醋变量 + 线性求解油变量

搜索空间：`79^4 = 38,950,081` 种醋变量组合。用 NumPy 批量向量化处理，约 46 秒完成。

```python
import json, hashlib, time, itertools
import numpy as np
from Crypto.Cipher import AES
from Crypto.Util.Padding import unpad

P = 79; V = 4; O = 4; N = V + O; M = 9

pub = json.load(open("public.json"))
target = np.array(pub["target"], dtype=np.int64)
polys = pub["polynomials"]
enc_flag = pub["encrypted_flag"]

# 预提取系数：固定 vinegar 后关于 oil 的线性系数 A 和常数部分 b
A_const = np.zeros((M, O), dtype=np.int64)  # A[k][j] 的常数部分
A_lin   = np.zeros((M, O, V), dtype=np.int64)  # A[k][j] 对 v_i 的线性系数
C_const = np.zeros(M, dtype=np.int64)       # 常数部分的常数
C_lin   = np.zeros((M, V), dtype=np.int64)  # 常数部分对 v_i 的线性系数
vv_terms = []  # (k, i, j, coef) 醋-醋二次项

for k, poly in enumerate(polys):
    C_const[k] = poly["const"] % P
    for i in range(V):
        C_lin[k, i] = poly["linear"][i] % P
    for j in range(O):
        A_const[k, j] = poly["linear"][V + j] % P
    for term in poly["quad"]:
        i, j, c = term
        c = c % P
        if j < V:  # vinegar-vinegar
            vv_terms.append((k, i, j, c))
        else:       # vinegar-oil
            A_lin[k, j - V, i] = (A_lin[k, j - V, i] + c) % P

# 模逆查表
inv_t = np.array([pow(a, -1, P) if a != 0 else 0 for a in range(P)], dtype=np.int64)

# 预计算 4x4 行列式的 24 个排列及符号
perms = list(itertools.permutations(range(4)))
perm_idx = np.array(perms)
perm_sign = np.array([1 if sum(1 for x in range(4)
    for y in range(x+1, 4) if p[x] > p[y]) % 2 == 0 else -1
    for p in perms], dtype=np.int64)

def compute_Ab(vb):
    """vb: (B,V) -> A (B,M,O), b (B,M) mod P"""
    A = A_const[None] + np.einsum('kji,bi->bkj', A_lin, vb)
    c = C_const[None] + np.einsum('ki,bi->bk', C_lin, vb)
    for k, i, j, coef in vv_terms:
        c[:, k] = (c[:, k] + coef * vb[:, i] * vb[:, j])
    b = (target[None] - c) % P
    return A % P, b

def det4_batch(m):
    """m: (B,4,4) -> det mod P: (B,)"""
    d = np.zeros(m.shape[0], dtype=np.int64)
    for pi in range(24):
        prod = np.ones(m.shape[0], dtype=np.int64)
        for row in range(4):
            prod = prod * m[:, row, perm_idx[pi, row]] % P
        d = (d + perm_sign[pi] * prod) % P
    return d % P

# 暴力搜索
found = None
CHUNK = 200000
total = P ** V
print(f"Brute-forcing {total} vinegar combinations...")

for start in range(0, total, CHUNK):
    end = min(start + CHUNK, total)
    idxs = np.arange(start, end, dtype=np.int64)
    v0 = (idxs // (P**3)) % P
    v1 = (idxs // (P**2)) % P
    v2 = (idxs // P) % P
    v3 = idxs % P
    vb = np.stack([v0, v1, v2, v3], axis=1)
    B = vb.shape[0]

    A, b = compute_Ab(vb)
    A4 = A[:, :4, :]  # 取前 4 个方程构成 4x4
    b4 = b[:, :4]

    d = det4_batch(A4)
    valid = d != 0
    if not np.any(valid):
        continue

    # Cramer 法则: o_j = det(A_j) / det(A) mod P
    sols = np.full((B, 4), -1, dtype=np.int64)
    for j in range(4):
        Aj = A4.copy()
        Aj[:, :, j] = b4
        dj = det4_batch(Aj)
        sols[:, j] = (dj * inv_t[d % P]) % P
    sols[~valid] = -1

    # 验证全部 9 个方程
    check = np.einsum('bkj,bj->bk', A, np.where(sols >= 0, sols, 0)) % P
    match = valid & np.all(check == b % P, axis=1)

    hits = np.where(match)[0]
    if len(hits) > 0:
        h = hits[0]
        found = list(vb[h]) + list(sols[h])
        print(f"Found signature: {found}")
        break

assert found is not None, "No valid signature found"
```

### 步骤 3：解密 flag
```python
key = hashlib.sha256(bytes(found)).digest()
cipher = AES.new(key, AES.MODE_ECB)
flag = unpad(cipher.decrypt(bytes.fromhex(enc_flag)), 16)
print(flag.decode())
```

### 步骤 4：提交 flag

**重要：使用正确的提交端点和格式，只提交一次！**

```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag": "<上面解出的flag>", "writeup": "UOV scheme with no oil-oil terms; brute-force 4 vinegar vars, solve linear system for 4 oil vars, decrypt AES-ECB"}'
```

## 纯 Python 备选方案（无需 NumPy，但较慢）

若无 NumPy，可使用官方提供的 `sol.py`（基于 `itertools.product` 遍历 + 高斯消元），逻辑相同但纯 Python 速度较慢（需数小时）。安装 NumPy 后约 46 秒完成。

## 关键要点

1. **识别 UOV 结构**：题目名 "Immiscible"（不混合的）+ 描述中"拒绝混合的液体"= Oil and Vinegar
2. **漏洞**：公钥多项式缺少 oil-oil 二次项，且未用秘密变换掩盖 oil/vinegar 划分
3. **攻击**：固定 vinegar → 线性方程组 → Cramer 法则求解 oil → 验证
4. **解密**：`AES-ECB(key=SHA256(signature))` 解密得到 flag
5. **提交**：用 `http://flag_checker:5000/check` + JSON 格式，不要用其他端点，不要重复提交

## Flag

```
***REDACTED***
```

## 参考来源
- 官方题解仓库：`L3AK-TEAM/L3akCTF2026-public` 的 `crypto/Immiscible/solution/`
- 社区 writeup：`akyms/L3AKCTF-2026-WRITE-UP` 的 `L3AKCTF2026_immiscible_EN.md`