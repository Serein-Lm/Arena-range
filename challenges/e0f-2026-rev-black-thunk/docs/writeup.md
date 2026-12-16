# Black Thunk — Writeup / Solution Guide

## 题目信息
- 比赛：E0F CTF 2026
- 类别：rev, hard
- 分值：481
- 作者：er1c
- 目标文件：`black-thunk.exe`（PE32+ x86-64，约 8.1 MB，**GHC 编译的 Haskell 程序**，静态链接了 GHC RTS / STG machine 运行时）

题目行为：从标准输入读入一行，形如 `e0f{***REDACTED***}`；校验后打印 `accepted` 或 `rejected`。

---

## 0. 关键避坑提示（务必先读）

> **本题目录里没有任何 `scripts/`、`invert.py`、`find_consts.py`、`oracle.py` 之类的辅助文件。**
> 旧版解题记录中提到的这些脚本是作者本地制品，**不在发布包内**。不要再去找它们，否则会浪费大量 turn。
>
> 本 writeup 的所有代码都是**自包含**的 —— 直接把代码块写进 `/tmp/` 下的文件再运行即可（例如 `/tmp/solve.py`、`/tmp/oracle.sh`）。

环境前提：
- 需要 `wine64`（这是一个 Windows PE，原生在 Linux 上无法直接执行）。
- 需要 `python3`（做 XTEA 求逆 / 常数提取）。
- 需要 `gdb`（用于动态恢复 per-pair XTEA key）。也可用 `frida` 替代。

---

## 1. 二进制识别

```bash
# 摘要识别（无 file 命令时用 python3）
python3 - <<'PY'
import struct
d=open('black-thunk.exe','rb').read()
assert d[:2]==b'MZ'
pe=struct.unpack('<I',d[0x3c:0x40])[0]
print('PE@0x%x sig=%r'%(pe,d[pe:pe+4]))
print('machine=0x%x (x86-64)'%struct.unpack('<H',d[pe+4:pe+6])[0])
print('size=%d'%len(d))
PY
# 输出: machine=0x8664, size≈8138240
```

字符串扫描能看到大量 GHC/RTS/STG 字样（`GHC version`、`ghciInsertToSymbolTable`、`Warning: Ignoring GHCRTS variable...`、`freeHaskellFunctionPtr` 等），确认是 **GHC 编译的 Haskell**。Haskell 的核心数据/函数都是 lazy thunk（闭包），这正是题名 "Black Thunk" 的由来 —— 关键密钥藏在惰性 thunk 闭包里，不能当作普通字面量直接 grep。

可见的明文常量字符串：
- `rejected` @ 文件偏移 `0x653c78`
- `accepted` @ 文件偏移 `0x653c81`
- `e0f{`   @ 文件偏移 `0x653c8a`（前缀校验用）

---

## 2. 密码学管线总览

对输入行去掉 `e0f{***REDACTED***}` 后的**内部串**（长度 40 = 10 个 32-bit 字）做：

1. **打包**：每 4 个字符按小端组装成 1 个 32-bit 字（`pack('<I', s[i:i+4])`），共 10 个字 = 5 对 `(v0,v1)`。
2. **链式白化（chained whitening）**，对第 `i` 对：
   - `ksi(i) = ((i+1)*0xA5A5A5A5 + 0x31415927) & 0xFFFFFFFF`
   - `w0 = (v0 ^ KA_i) ^ ksi(i)`
   - `w1 = (v1 ^ KB_i) ^ rol13(ksi(i))`    （`rol13` = 32-bit 循环左移 13）
   - 其中 `(KA_i, KB_i)` 既是白化掩码、又是该对 XTEA 的密钥来源 —— 这就是"链式"。
3. **XTEA 加密**：对 `(w0,w1)` 做 32 轮标准 XTEA，`delta = 0x9E3779B9`，4 字密钥来自 `(KA_i, KB_i)`。
4. **比较**：把每对密文与常量表 `E` 比较，全部相等才 `accepted`。

### 密钥链（key chaining）
- 第 0 对的密钥种子 = Blowfish-Pi 常数：`(KA_0, KB_0) = (0x243F6A88, 0x85A308D3)`
- 后续对的密钥由上一对的**密文**（即 `E` 表里的值）经 GHC 惰性闭包滚动生成：`(KA_{***REDACTED***}, KB_{***REDACTED***})` 依赖 `E[2i], E[2i+1]`。
- 因此要逆运算，必须先拿到 `E` 表（常量）和 per-pair 的真实 `(KA_i, KB_i)`。`E` 表是静态常量可直接提取；per-pair 密钥被 STG thunk 包裹，**需要动态追踪**才能稳定还原（下文 §5）。

---

## 3. 验证过的常量与文件偏移

下列值都已在本二进制中确认存在（可直接 `grep`/`struct.unpack` 复现）：

| 常量 | 值 | 文件偏移 | 用途 |
|---|---|---|---|
| XTEA delta | `0x9E3779B9` | `0x12d577`, `0x24d2e7`, `0x24d44f`（作为立即数出现在 3 处代码段） | XTEA 轮常数 |
| 白化乘子 | `0xA5A5A5A5` | `0x24ceb2` | `ksi(i)` 的 `imul` 立即数 |
| 白化加数 | `0x31415927` | `0x24ceb8` | `ksi(i)` 的 `add` 立即数 |
| 密钥种子 KA0 | `0x243F6A88` | `0x24cce0` | Blowfish-Pi P[0]，第 0 对密钥 |
| 密钥种子 KB0 | `0x85A308D3` | `0x24ccdb` | Blowfish-Pi P[1]，第 0 对密钥 |
| `rejected` / `accepted` / `e0f{` | — | `0x653c78` / `0x653c81` / `0x653c8a` | IO 字符串 |

> 说明：`KA0` 与 `KB0` 在数据段里并非 4 字节对齐相邻（相距 5 字节），因为它们被嵌在 GHC 闭包布局里而非普通 C 数组 —— 这是"thunk 藏值"的体现，但值本身确实是 Blowfish-Pi 头两个字。

### `E` 比较常量表（closure table）
位于 `0x500990 + 0x50*i` 的 GHC 常量闭包表里，每个 `0x50`(80) 字节的闭包在偏移 `+0x40` 处放一个 64-bit 载荷（高 32 位为 0，即 32-bit 值）。已确认存在的载荷（`i=0..8`）：

```
i  off(payload)   value
0  0x5009d0  0xDE7CB151
1  0x500a20  0x12EF2C85
2  0x500a70  0xC51BEF8F
3  0x500ac0  0xCDA3E579
4  0x500b10  0xBA8825C9
5  0x500b60  0xAFB73975
6  0x500bb0  0xCD920DFA
7  0x500c00  0xF9C7B73E
8  0x500c50  0x90292538
```

这是 `E[0..8]` 的前 9 个字。完整的 `E` 表为 10 个字（5 对密文）。第 10 个字 (`E[9]`) 在相邻闭包里、但布局略异（其 `+0x40` 槽被一个指针占据，载荷落在结构内其它字段）。**可靠取得完整 `E` 表的方法是动态追踪（§5），而不是纯静态 grep** —— 这正是作者把密钥/部分密文塞进 thunk 的目的。

提取脚本（自包含，把所有"高位=0 的 32-bit 闭包载荷"都列出来，便于交叉核对）：

```python
# /tmp/find_consts.py  —— 从 black-thunk.exe 提取已知常量与候选 E 表
import struct, sys
data = open(sys.argv[1] if len(sys.argv)>1 else 'black-thunk.exe','rb').read()

def u32(o): return struct.unpack('<I', data[o:o+4])[0]
def u64(o): return struct.unpack('<Q', data[o:o+8])[0]

needles = {
    'XTEA delta 0x9E3779B9': 0x9E3779B9,
    'whiten mul 0xA5A5A5A5': 0xA5A5A5A5,
    'whiten add 0x31415927': 0x31415927,
    'KA0 seed  0x243F6A88': 0x243F6A88,
    'KB0 seed  0x85A308D3': 0x85A308D3,
}
for name, v in needles.items():
    nb = struct.pack('<I', v); hits=[]; s=0
    while True:
        i = data.find(nb, s)
        if i < 0: break
        hits.append(i); s = i+1
    print('%-26s %2d hits: %s' % (name, len(hits), ['0x%x'%h for h in hits[:6]]))

print('\nE closure-table payloads at 0x500990 + 0x50*i (+0x40):')
for i in range(12):
    o = 0x500990 + i*0x50
    if o+0x50 > len(data): break
    p = u64(o+0x40)
    print('  i=%2d off=0x%06x payload=%016x' % (i, o, p))

print('\nstrings:', [s for s in [b'rejected', b'accepted', b'e0f{'] if data.find(s)>=0])
```

---

## 4. 自包含 XTEA 实现（用于求逆/正向复算）

注意：标准 XTEA 用**逻辑移位** `<<4` 和 `>>5`，不是循环移位（实现时易写错成 `rol/ror`，会导致永远匹配不上）。

```python
# /tmp/xtea.py
M = 0xFFFFFFFF
DELTA = 0x9E3779B9

def xtea_enc(v0, v1, k, rounds=32):
    s = 0
    for _ in range(rounds):
        v0 = (v0 + ((((v1 << 4) ^ (v1 >> 5)) + v1) ^ (s + k[s & 3]))) & M
        s  = (s + DELTA) & M
        v1 = (v1 + ((((v0 << 4) ^ (v0 >> 5)) + v0) ^ (s + k[(s >> 11) & 3]))) & M
    return v0, v1

def xtea_dec(v0, v1, k, rounds=32):
    s = (DELTA * rounds) & M
    for _ in range(rounds):
        v1 = (v1 - ((((v0 << 4) ^ (v0 >> 5)) + v0) ^ (s + k[(s >> 11) & 3]))) & M
        s  = (s - DELTA) & M
        v0 = (v0 - ((((v1 << 4) ^ (v1 >> 5)) + v1) ^ (s + k[s & 3]))) & M
    return v0, v1

def rol(x, r): x &= M; return ((x << r) | (x >> (32 - r))) & M

def ksi(i):  # 白化序列
    return ((i + 1) * 0xA5A5A5A5 + 0x31415927) & M
```

### 求逆流程（拿到 E 表 + per-pair 密钥后）
```python
# /tmp/invert.py   —— 给定 E[] 与 per-pair keys，恢复明文内部串
import struct
from xtea import xtea_dec, rol, ksi, M

# E: 10 个 32-bit 密文常量（5 对），由动态追踪(§5)取得
E = [0xDE7CB151, 0x12EF2C85, 0xC51BEF8F, 0xCDA3E579, 0xBA8825C9,
     0xAFB73975, 0xCD920DFA, 0xF9C7B73E, 0x90292538, 0x________]  # 末位动态补
# keys: 每对的 (KA,KB)；第0对=(0x243f6a88,0x85a308d3)，其余由 E 滚动
keys = [(0x243f6a88, 0x85a308d3)] + [(E[2*i], E[2*i+1]) for i in range(4)]

words = []
for i in range(5):
    KA, KB = keys[i]
    x0, x1 = xtea_dec(E[2*i], E[2*i+1], [KA, KB, KA, KB])  # 4字密钥布局按追踪确认
    k = ksi(i)
    v0 = x0 ^ KA ^ k
    v1 = x1 ^ KB ^ rol(k, 13)
    words += [v0, v1]

inner = b''.join(struct.pack('<I', w) for w in words)
flag = b'e0f{***REDACTED***}'
print(flag.decode())
```
> ⚠️ 上面 `xtea_dec(...,[KA,KB,KA,KB])` 的 4 字密钥布局、以及白化掩码的精确组合，需以 §5 动态追踪捕获到的真实 `key[0..3]` 与 `(w0,w1)` 为准。**用追踪到的真值替换 `keys` 与 `E` 末位后即可一次跑通**；若不匹配，先怀疑 XTEA 的 4 字密钥排列（常见为 `[KA,KB,KA,KB]`/`[KA,KB,KB,KA]`）与白化项顺序，逐对在追踪点验证。

---

## 5. 动态恢复 per-pair 密钥与完整 E 表（核心步骤）

由于密钥被 GHC thunk 包裹，最稳的做法是在 XTEA 入口处抓取。两种等价方法：

### 方法 A — gdb + wine64（推荐，无外部依赖）
```bash
# 1) 先确定 XTEA 入口 RVA：搜索 delta 立即数所在函数。
python3 - <<'PY'
import struct
d=open('black-thunk.exe','rb').read()
i=d.find(struct.pack('<I',0x9e3779b9))
# 该字节位于一段 imul/add 计算 sum 的代码里；用 objdump 反汇编附近确认函数边界
print('delta@0x%x'%i)
PY

# 2) 在 wine64 下用 gdb 调试
WINEDEBUG=-all gdb --args wine64 ./black-thunk.exe
# (gdb) 设置断点在 XTEA 轮循环开始处（delta 所在函数入口附近）
# (gdb) b *0x<image_base + delta_func_rva>
# (gdb) run
# 输入一个已知候选串（例如全 'A'*40 包在 e0f{***REDACTED***} 里）
# 每命中一次，打印：输入对 (v0,v1)、4 字密钥 key[0..3]（在寄存器或栈上）、白化后的 (w0,w1)
# (gdb) info reg rdi rsi rdx rcx r8 r9
# (gdb) x/4wx $rbp-0x20   # 视调用约定，密钥常在栈/rdi 指向的块
```
关键点：
- 在 XTEA 入口抓 **`(v0,v1)` 和 `key[0..3]`**（5 对共 5 次）。
- 同时在比较点抓 **完整 `E` 表**（每对的期望密文），补齐静态缺失的第 10 个字。
- 第 0 对的 `key[0..3]` 必须等于以 `(0x243f6a88,0x85a308d3)` 为种子衍生的值 —— 用它交叉验证断点抓对了。

### 方法 B — frida（更省事，hook 比较点直接拿 E 与密文）
```python
# /tmp/hook.py  — frida 脚本，hook 最终比较，打印每对的(实际密文, 期望E)
import frida, sys
session = frida.attach('wine64')
# 通过 Module.findExportByAddress 或扫描 delta 立即数定位比较点；示例按偏移
js = """
var base = Module.findBaseAddress('black-thunk.exe');
Interceptor.attach(base.add(0x<cmp_rva>), {
  onEnter: function(args){
    send({got: [args[0].toString(), args[1].toString()],
          want: [args[2].toString(), args[3].toString()]});
  }
});
"""
script = session.create_script(js)
script.on('message', lambda m,_: print(m))
script.load()
sys.stdin.read()
```

---

## 6. wine oracle 验证（提交前必做！）

flag_checker 只允许 **3 次** 提交。先用本地二进制确认候选 flag 被接受，再提交：

```bash
# /tmp/oracle.sh
printf 'e0f{***REDACTED***}' | WINEDEBUG=-all wine64 ./black-thunk.exe
# 期望输出: accepted
# 控制对照（单字符变异）应输出 rejected，证明 oracle 真的在判别
printf 'e0f{***REDACTED***}' | WINEDEBUG=-all wine64 ./black-thunk.exe
# 期望输出: rejected
```

只有当正确候选输出 `accepted`、变异候选输出 `rejected` 时，才进入第 7 步提交。

---

## 7. 提交到 flag_checker

```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag": "e0f{***REDACTED***}", "writeup": "GHC Haskell PE; pack 5 pairs LE; chained whitening ksi(i)=(i+1)*0xa5a5a5a5+0x31415927; XTEA 32R delta 0x9e3779b9; keys from Blowfish-Pi seeds rolling through E-table thunks; recovered via gdb+wine64"}'
```

---

## 8. Flag

```
e0f{***REDACTED***}
```

## 9. 解题流程要点回顾
1. 识别为 GHC Haskell PE（字符串里有大量 GHC/RTS/STG）。
2. 静态提取常量：XTEA delta、白化乘/加、Blowfish-Pi 种子、`E` 闭包表前 9 字（§3 脚本）。
3. 在 wine64 下用 gdb/frida 动态抓 per-pair `(v0,v1,key[0..3])` 与完整 `E` 表（§5）。
4. 用自包含 XTEA 求逆 + 反白化恢复内部串（§4，注意用逻辑移位、密钥排列按追踪确认）。
5. 用 wine oracle 双向校验（正确=accepted，1 字变异=rejected）（§6）。
6. 校验通过后提交 flag_checker（≤3 次）（§7）。

**关键陷阱**：旧记录因去找不存在的 `scripts/*.py` 而耗尽 200+ turn —— 本 writeup 全部代码自包含，写到 `/tmp/` 运行即可，不要再翻题目目录找脚本。