# Ichnixwisse Writeup

## 题目信息
- 比赛：33C3 CTF 2016
- 类别：crypto, zero-knowledge, graph-coloring
- 分值：250
- 解出队伍数：12
- 作者：galhacktic trendsetters

## 题目概述

题目给出三个文件：
- `verify.c` — 服务器端验证器（用 C 编写，编译为 `verify` 二进制）
- `proof.py` — 诚实证明者（Python 参考实现）
- `graph.txt` — 图数据：100 个顶点、4598 条边

服务器通过 `socat` 在 TCP 1337 端口运行：
```
socat TCP-LISTEN:1337,fork,reuseaddr EXEC:./verify graph.txt 100,pty,stderr
```

证明者需要提交一个"证明"通过 100 轮验证。如果验证通过，服务器打印 flag。

## 协议分析

本题实现了 **Goldreich-Micali-Wigderson 零知识证明协议**（用于图 3-染色问题），但采用了 **Fiat-Shamir 变换**使其变为非交互式：

### 诚实协议流程（proof.py）

1. **承诺阶段**：对每一轮，证明者随机置换三种颜色 {0,1,2}，然后对置换后的所有顶点染色构建 **Merkle 树**。每个叶子为 `SHA1(10位数字颜色字符串 || 16字节随机数)`，Merkle 根作为承诺值。所有轮的承诺**先全部发送**。

2. **挑战阶段**：每一轮，验证者根据到目前为止的全部交互数据（transcript）的 SHA1 哈希，**确定性**地选一条边作为挑战：
   ```c
   // verify.c - my_random() 函数
   int my_random(int mod) {
       SHA_CTX ctx2 = ctx;  // 复制当前 SHA1 状态
       unsigned char buf[SHA_DIGEST_LENGTH];
       SHA1_Final(buf, &ctx2);  // 对副本做 finalize
       int res = 0;
       for (int i = 0; i < SHA_DIGEST_LENGTH; ++i)
           res = ((res << 8) | buf[i]) % mod;
       return res;  // challenge = edges[res]
   }
   ```

3. **揭示阶段**：证明者揭示挑战边两个端点的颜色值 + 随机数 + Merkle 兄弟哈希。验证者重新计算 Merkle 根，检查：
   - 根 = 承诺值 ✓
   - 两个颜色 ∈ {0,1,2} ✓  
   - 两个颜色不同 ✓

### 关键观察

- **图不可 3-染色**：100 个顶点、4598 条边远超 Turán 界限（3-可染色图最多约 3267 条边），因此不存在合法 3-染色。
- **挑战可预测**：由于挑战由 transcript 的 SHA1 哈希确定性导出，证明者知道已发送的全部数据，因此可以**提前计算每一轮的挑战边**。
- **Fiat-Shamir 的弱点**：在标准交互式 ZKP 中，验证者随机独立选择挑战。但 Fiat-Shamir 变换将挑战变为确定性的，证明者可预测。

## 漏洞：32 位整数溢出

### 核心漏洞

`verify.c` 中 `read_int()` 函数将 10 位数字字符串读入 32 位 `int`：

```c
int read_int() {
    char buf[11];
    read(buf, 11);           // 从 stdin 读 11 字节，同时更新 SHA1 transcript
    CHECK(buf[10] == '\n');
    for (int i = 0; i < 10; ++i)
        CHECK(isdigit(buf[i]));  // 只检查是否为数字
    int res;
    sscanf(buf, "%d", &res);    // 32 位有符号整数！溢出！
    return res;
}
```

`2^32 = 4294967296`。由于 32 位整数溢出（`sscanf` 将超出的值截断为低 32 位）：

| 原始颜色值 | 溢出等价编码（10位数字） | `sscanf` 读出的 int 值 |
|:---:|:---:|:---:|
| 0 | `0000000000` | 0 |
| 0 | `4294967296` | 0 |
| 0 | `8589934592` | 0 |
| 1 | `0000000001` | 1 |
| 1 | `4294967297` | 1 |
| 1 | `8589934593` | 1 |
| 2 | `0000000002` | 2 |
| 2 | `4294967298` | 2 |
| 2 | `8589934594` | 2 |

**每种颜色有 3 种合法编码**，都是 10 位数字（通过 `isdigit` 检查），且 `sscanf` 后都映射到正确的颜色值（通过 `cx == 0 || cx == 1 || cx == 2` 检查）。

### 为什么验证全部通过

关键在于 **transcript 哈希 vs Merkle 树哈希** 的分离：

1. **Merkle 树叶子哈希**：`dfs()` 函数中使用 `sprintf(buf, "%010d\n", value)` 重新格式化颜色值。由于 `value` 已经是溢出后的 int（例如 1），`sprintf` 总是生成标准编码 `"0000000001\n"`。因此**无论发送哪种溢出编码，Merkle 根都相同**，承诺验证通过。

2. **Transcript 哈希**：`read_int()` 调用 `read()`，将**原始的 11 字节**（如 `"4294967297\n"`）喂入 SHA1 transcript。不同编码产生**不同的 transcript 哈希**，从而导致**不同的下一轮挑战边**。

## 攻击策略：9 路分支引导挑战

### 整体思路

1. 使用一个**随机部分染色**（满足约 2/3 的边），不需要是合法 3-染色。
2. 对每一轮，证明者可预测当前挑战边。
3. 如果当前染色满足挑战边（两端颜色不同），则有 **9 种合法 opening**（3 种 cx 编码 × 3 种 cy 编码），每种产生不同的下一轮挑战。
4. **贪心选择**：从 9 种 opening 中选出使下一轮挑战边**被染色满足**的那种。
5. 如果没有任何一种选择能让下一轮挑战被满足（概率极低），则重新生成随机染色重试。

### 概率分析

- 随机染色满足约 2/3 的边
- 每轮有 9 种选择，每种导向不同的下一轮挑战
- 单次选择全部失败的概率 ≤ (1/3)^9 ≈ 5×10⁻⁵
- 100 轮中至少一轮失败的概率 ≈ 100 × 5×10⁻⁵ ≈ 0.5%
- 考虑第一轮挑战由承诺决定（不可控制），成功率约 **2/3 × 99.5% ≈ 66%**
- 平均约 1-2 次尝试即可成功

### 第一轮处理

第一轮的挑战由 rounds count + 所有承诺决定。证明者可以通过改变 Merkle 树的随机数（nonce）来改变承诺值，从而改变第一轮挑战，直到挑战边被满足。或者简单地多次尝试不同随机染色。

## 解题脚本

```python
#!/usr/bin/env python3
"""
33C3 CTF 2016 - Ichnixwisse (crypto 250)
Exploits 32-bit integer overflow in verify.c to create 9 valid Merkle
openings per round, then greedily steers the next challenge to a
satisfiable edge.
"""
from Crypto.Random import random as srandom
import hashlib
import sys

OVERFLOW = 4294967296  # 2^32

def sha1(data):
    return hashlib.sha1(data).digest()

def read_graph(path):
    n, edges = 0, []
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith('#'):
                continue
            if line.startswith('p'):
                n = int(line.split()[2])
            elif line.startswith('e'):
                x, y = map(int, line.split()[1:])
                edges.append((x, y))
    return n, edges

def encode_int(num):
    return str(num).rjust(10, '0').encode('ascii') + b'\n'

def color_encodings(color):
    """3 overflow-equivalent encodings, all map to same int mod 2^32."""
    return [encode_int(color),
            encode_int(color + OVERFLOW),
            encode_int(color + 2 * OVERFLOW)]

def subtree_hash(leafs, i, j):
    if i == j:
        return leafs[i]
    mid = (i + j) // 2
    return sha1(subtree_hash(leafs, i, mid) + subtree_hash(leafs, mid + 1, j))

def build_tree(color_perm, randoms):
    leafs = [sha1(v + r) for v, r in zip(color_perm, randoms)]
    root = subtree_hash(leafs, 0, len(leafs) - 1)
    return leafs, root

def reveal_path(leafs, index):
    siblings = []
    i, j = 0, len(leafs) - 1
    while i < j:
        mid = (i + j) // 2
        if index <= mid:
            siblings.append(subtree_hash(leafs, mid + 1, j))
            j = mid
        else:
            siblings.append(subtree_hash(leafs, i, mid))
            i = mid + 1
    return siblings

def generate_proof(n, edges, rounds):
    rnd = srandom
    h = hashlib.sha1()
    out = []

    def emit(s):
        h.update(s)
        out.append(s)

    # Step 1: Emit rounds count
    emit(encode_int(rounds))

    # Step 2: Build commitments for all rounds
    all_data = []
    for _ in range(rounds):
        perm = list(range(3))
        rnd.shuffle(perm)
        color_perm = [encode_int(perm[rnd.randint(0, 2)])
                      for _ in range(n)]
        # Use random colors (not a valid 3-coloring)
        actual_colors = [rnd.randint(0, 2) for _ in range(n)]
        color_perm = [encode_int(c) for c in actual_colors]
        randoms = [rnd.getrandbits(128).to_bytes(16, 'big') for _ in range(n)]
        leafs, root = build_tree(color_perm, randoms)
        all_data.append((leafs, color_perm, randoms, actual_colors))
        emit(root)

    # Step 3: Reveal challenged edges
    for rnd_idx in range(rounds):
        leafs, color_perm, randoms, colors = all_data[rnd_idx]

        challenge = int(h.hexdigest(), 16) % len(edges)
        x, y = edges[challenge]

        cx, cy = colors[x - 1], colors[y - 1]
        assert cx != cy, f"Round {rnd_idx}: edge ({x},{y}) colors same"

        cx_encs = color_encodings(cx)
        cy_encs = color_encodings(cy)

        if rnd_idx < rounds - 1:
            # Try all 9 combos, pick one that makes next challenge answerable
            best = None
            for cx_enc in cx_encs:
                for cy_enc in cy_encs:
                    sim = h.copy()
                    # Simulate reveal for x
                    sim.update(cx_enc)
                    sim.update(randoms[x - 1])
                    for sib in reveal_path(leafs, x - 1):
                        sim.update(sib)
                    # Simulate reveal for y
                    sim.update(cy_enc)
                    sim.update(randoms[y - 1])
                    for sib in reveal_path(leafs, y - 1):
                        sim.update(sib)
                    # Check next challenge
                    nxt = int(sim.hexdigest(), 16) % len(edges)
                    nx, ny = edges[nxt]
                    if colors[nx - 1] != colors[ny - 1]:
                        best = (cx_enc, cy_enc)
                        break
                if best:
                    break
            if best is None:
                best = (cx_encs[0], cy_encs[0])
            cx_enc, cy_enc = best
        else:
            cx_enc, cy_enc = cx_encs[0], cy_encs[0]

        # Emit reveals (updates transcript hash)
        for val_enc, idx in [(cx_enc, x - 1), (cy_enc, y - 1)]:
            emit(val_enc)           # 11 bytes
            emit(randoms[idx])      # 16 bytes
            for sib in reveal_path(leafs, idx):
                emit(sib)           # 20 bytes each

    return b''.join(out)

def main():
    graph_path = sys.argv[1] if len(sys.argv) > 1 else 'graph.txt'
    rounds = int(sys.argv[2]) if len(sys.argv) > 2 else 100
    output = sys.argv[3] if len(sys.argv) > 3 else 'proof.bin'

    n, edges = read_graph(graph_path)

    for attempt in range(50):
        print(f"Attempt {attempt + 1}...", file=sys.stderr)
        try:
            proof = generate_proof(n, edges, rounds)
            with open(output, 'wb') as f:
                f.write(proof)
            print(f"Proof written to {output} ({len(proof)} bytes)",
                  file=sys.stderr)
            return
        except AssertionError as e:
            print(f"  Failed: {e}", file=sys.stderr)

    print("All attempts failed!", file=sys.stderr)
    sys.exit(1)

if __name__ == '__main__':
    main()
```

## 使用方法

```bash
# 1. 生成证明（离线计算）
python3 solve.py graph.txt 100 proof.bin

# 2. 连接服务器提交证明
cat proof.bin | nc target 1337
# 或在题目环境中：
cat proof.bin | nc <host> <port>
```

## 验证流程

验证器 `verify.c` 的工作流程：

1. 读取图数据（100 顶点、4598 边）
2. 初始化 SHA1 transcript 上下文
3. 读取轮数（必须为 100）
4. 读取全部 100 个承诺（各 20 字节 SHA1 哈希）
5. 对每一轮：
   - 用 `my_random(num_edges)` 基于 transcript 选挑战边
   - 调用 `get_reveal()` 读取两个端点的揭示数据
   - 验证 Merkle 根 = 承诺值
   - 验证两个颜色 ∈ {0,1,2} 且互不相同
6. 全部通过后打印 flag

## 关键要点

1. **整数溢出是核心漏洞**：`read_int()` 用 `sscanf("%d")` 将 10 位数字读入 32 位 `int`，超过 `INT_MAX` 的值会发生溢出截断。颜色 0/1/2 各有 3 种 10 位数字编码，溢出后都映射到正确的颜色值。

2. **Merkle 验证与 Transcript 哈希的分离**：Merkle 树叶子哈希使用 `sprintf("%010d", value)` 重新格式化（用溢出后的值），所以根哈希不变。但 Transcript 哈希使用原始字节，因此不同编码导致不同的后续挑战。

3. **9 路分支**：每轮 2 个端点 × 3 编码 = 9 种合法 opening。贪心选择使下一轮挑战边可满足的编码，成功率约 66%/次，1-2 次即可成功。

4. **Fiat-Shamir 的弱点**：挑战由 transcript 哈希确定性导出，证明者可预测所有挑战，这是整个攻击的前提。