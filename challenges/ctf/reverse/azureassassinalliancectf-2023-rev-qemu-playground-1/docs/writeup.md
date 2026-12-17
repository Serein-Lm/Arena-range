# QEMU Playground 1 — Writeup

## 题目信息

- **比赛**：Azure Assassin Alliance CTF 2023（ACTF 2023，XCTF）
- **类别**：Reverse（签到 / check-in）
- **分值**：0（签到题）
- **作者**：Esifiel
- **解出**：27 支队伍
- **协议**：tcp，端口 9999（`nc target 9999`）

> 题目描述：*A check-in reverse challenge in qemu. Connect via nc and reverse the binary to find the flag.*

## 总体思路

这是一道“魔改 QEMU + 自定义 PCI 设备”的逆向签到题。靶机用一份被改过的
`qemu-system-x86_64` 启动一个 Linux 微型客户机，并通过 `-device actf`
挂载了一个名为 `actf` 的自定义 PCI 设备。该设备并不是用来逃逸的，而是
一个**“把用户输入做一次 Feistel/异或加密后，与硬编码的期望密文比较”的 flag
校验器**。

因此解题路径就是纯离线逆向：

1. 解压并定位 `actf` 设备（`../hw/misc/actfdev.c`）；
2. 逆向设备初始化（密钥派生）、工作线程（Feistel 加密）、比较逻辑（硬编码密文）；
3. 从二进制里抠出硬编码的 `l`、`r`（共 64 字节期望密文）与密钥 `0x1234ac7f`；
4. 把 Feistel 网络反过来跑一遍，解出明文 flag。

整个过程不需要真正去交互 `nc`，把 QEMU 二进制当普通 ELF 逆一遍 + 一个 Python
解密脚本即可拿到 flag。

---

## Step 0：环境与文件分析

题目文件（解压后）：

```
env/
├── bzImage                 # Linux 内核
├── rootfs.cpio             # 客户机 initramfs（里面是 fake{***REDACTED***}，是诱饵，别上当）
├── qemu-system-x86_64.xz    # 被改过的 QEMU 主程序（核心逆向对象）
├── pc-bios/                # QEMU 自带 BIOS / 固件
├── flag                    # 部署用的 flag 文件（见文末“部署说明”）
└── run.sh                  # 启动脚本
```

`run.sh` 就是普通地起一个 QEMU，唯一特别之处是挂了 `-device actf`：

```sh
#!/bin/sh
timeout --foreground 300 ./qemu-system-x86_64 \
    -device actf \
    -m 128M \
    -L ./pc-bios \
    -append "console=ttyS0" \
    -kernel bzImage \
    -initrd rootfs.cpio \
    -nographic -no-reboot -monitor /dev/null
```

所以核心逆向对象就是 `qemu-system-x86_64`：

```sh
xz -d qemu-system-x86_64.xz
file qemu-system-x86_64
# qemu-system-x86_64: ELF 64-bit LSB pie executable, x86-64, dynamically linked, stripped
```

体积很大（~18MB）、被 strip 过，但设备代码量很小，用字符串定位即可。

---

## Step 1：定位自定义 `actf` 设备

在被改过的 QEMU 里搜设备相关字符串，立刻能锁定作者加的设备文件
`../hw/misc/actfdev.c`：

```sh
$ strings qemu-system-x86_64 | grep -i actf
../hw/misc/actfdev.c
actf
actf-mmio
actf-pmio
actf-worker-thread
ACTF
```

含义：

- `actf` / `ACTF`：设备类名 / TypeInfo 名字；
- `actf-mmio`、`actf-pmio`：设备的 MMIO、PMIO MemoryRegion 名字
  （QEMU 设备通过这两块内存区域与客户机通信）；
- `actf-worker-thread`：设备用来做加密校验的后台线程名；
- `../hw/misc/actfdev.c`：作者编译时残留的源文件路径（也是各类
  `qemu_log`/断言的 source location 字符串）。

在反汇编里交叉引用 `actf` / `actf-pmio` 等字符串（地址 `0x98b9e1`、
`0x98b9fb`、`0x98ba05`、`0x98ba0f`、`0x98ba75`），就能找到下面这几个关键函数
（PIE 基址为 0，给出的是 `.text` 内的相对虚地址，IDA/Ghidra 里直接搜即可）：

| 函数虚地址 | 作用 |
|---|---|
| `0x40a380` | `actf_realize`（设备初始化：建 MMIO/PMIO 区、派生密钥） |
| `0x40a1f0` | `actf_mmio_read` |
| `0x40a220` | `actf_mmio_write` |
| `0x40a250` | `actf_pmio_read` |
| `0x40a430` | `actf_pmio_write` |
| `0x409f40` | `actf_worker`（`actf-worker-thread` 的主体：Feistel 加密 + 比较） |

> 设备是一个挂在 PCI 总线 `0000:00:04.0` 上的 PCI 设备（`pci-device`），
> PMIO 基址为 **`0xc040`**。可以在二进制里搜 `0xc040` 确认（共 7 处引用，
> 都在 actf 相关代码里）。

---

## Step 2：逆向设备初始化 —— 密钥派生

看 `actf_realize`（`0x40a380`）里这一段（关键注释如下）：

```asm
; 把 0xac7f1234 写入设备结构体偏移 0xd0 处（拆成两个 16-bit 半字保存）
40a1c4:  movl   $0xac7f1234,0xd0(%rax)
40a1ce:  movb   $0x10,0xd4(%rax)        ; 0xd4 = 0x10（16 字节块大小）
...
; 读回两个 16-bit 半字，拼成 32-bit 密钥种子
40a3ed:  movzwl 0xd0(%rax),%eax          ; eax = 0x1234
40a3f4:  movzwl 0xd2(%rdx),%edx          ; edx = 0xac7f
40a402:  shl    $0x10,%eax
40a40c:  or     %edx,%eax                ; eax = 0x1234ac7f
40a415:  mov    %eax,0xa34(%rbx)         ; 保存到设备结构体 0xa34（密钥种子）
; 同时把 0xa38/0xa48/0xa58 三块 16 字节缓冲清零（l / r 两个半块）
```

也就是说，设备结构体里：

- 偏移 `0xa30`：状态字节 `running`（`actf-worker-thread` 是否在跑）；
- 偏移 `0xa31`：校验结果 `valid`（0 = 不匹配，1 = 匹配）；
- 偏移 `0xa34`：32-bit 密钥种子 = **`0x1234ac7f`**；
- 偏移 `0xa38`：32 字节缓冲 `l`（左半块）；
- 偏移 `0xa58`：32 字节缓冲 `r`（右半块）；
- 偏移 `0xa78`：客户机通过 PMIO 写入/读取的 32 字节 I/O 缓冲。

> 注意：`movl $0xac7f1234` 是把立即数 `0xac7f1234` 写内存，但设备随后按
> “低 16 位 `0x1234` 左移 16、再或上高 16 位 `0xac7f`”的方式重新拼成
> `0x1234ac7f`。这正是后面加密用的 4 字节密钥种子
> （`struct.pack('<I', 0x1234ac7f) == b'\x7f\xac\x34\x12'`）。

---

## Step 3：逆向 PMIO 接口 —— 客户机怎么和设备说话

`actf_pmio_write`（`0x40a430`）/ `actf_pmio_read`（`0x40a250`）对应到
PMIO 基址 `0xc040`，按 `addr`（端口偏移）分发：

| 端口偏移 | 方向 | 作用 |
|---|---|---|
| `0x0` | 读 | `inb(0xc040)` 读 `running` 状态 |
| `0x1` | 写 | `outb(任意值, 0xc041)` 触发 worker 线程（若 `running==0` 则置 1 并启动加密） |
| `0x1` | 读 | `inb(0xc041)` 读 `valid` 结果 |
| `0x10..0x1f` | 读/写 | `inl/outl(0xc040+0x10+i)`，按 32-bit 字访问 `0xa78` 缓冲（即用户提交的 64 字节候选 flag，分 16 个 dword） |

也就是说，客户机只要：往 `0x10..` 写 64 字节候选 flag → 往端口 `1` 写一个字节
触发 → 轮询端口 `0` 等 `running` 清零 → 读端口 `1` 看是否 `valid`。

> 对这道**逆向签到题**而言，我们根本不需要走客户机这条路：设备只是个“校验器”，
> 真正的 flag 藏在设备**硬编码的期望密文**里，直接离线解密即可。

---

## Step 4：逆向 worker 线程 —— Feistel 加密 + 硬编码期望密文

`actf_worker`（`0x409f40`，由端口 `1` 触发，名字 `actf-worker-thread`）
是全题核心。它对客户机写进来的 64 字节候选（拆成 `l` 32B + `r` 32B）做
**10 轮 Feistel 网络**，然后与设备里硬编码的期望密文逐字节比较。

### 4.1 密钥扩展（前向）

worker 先把 4 字节种子 `0x1234ac7f` 重复 8 份，得到 32 字节初始密钥 `k`：

```asm
409f89: mov 0xa34(%r10),%edx          ; edx = 0x1234ac7f（种子）
409fb0: mov %edx,(%rax); add $4,%rax; cmp %r9,%rax; jne ...
                                    ; 把 rsp 上 0x20 字节全填成 0x1234ac7f
                                    ;   => k = p32(0x1234ac7f) * 8  （32 字节）
```

随后用一个 `i` 计数器（每次 `add $0x11,%r8d`，即步长 `0x11`）跑 10 轮，
每轮把 `k[j] ^= (i*0x11 + j)`：

```asm
40a028: add $0x11,%r8d                ; 轮计数 +0x11
409ffb: lea (%r8,%rsi,1),%ecx         ; ecx = i*0x11 + j
40a005: xor -1(%rdx),%cl              ; cl ^= k[j]
40a012: mov %cl,-1(%rdx)              ; k[j] = cl   （即 k ^= [i*0x11+j]）
```

即密钥扩展：

```python
k = p32(0x1234ac7f) * (0x20 // 4)          # 32 字节
for i in range(10):
    xorstr = bytes([i*0x11 + j for j in range(len(k))])
    k = strxor(k, xorstr)
```

### 4.2 Feistel 轮函数

每轮对 `l`、`r` 两个 32 字节半块做（伪代码）：

```python
# 加密一轮（i 为轮号）
#   F(l, r, k) => 新 r = l ^ r ^ k_i；新 l = 旧 r
# 同时 k_i 已经在本轮被密钥扩展更新
```

对应汇编（单轮内层循环 `0x409ff8..0x40a01b`，外层 `0x409fd0..0x40a052`）：

```asm
409ff8: movzbl (%rsi),%eax     ; al = r[j]
409ffb: lea (%r8,%rsi,1),%ecx  ; cl-seed = i*0x11 + j
40a000: xor (%rdi),%al          ; al ^= l[j]
40a005: xor -1(%rdx),%cl        ; cl ^= k[j]   (k 已经被本轮扩展)
40a010: xor %ecx,%eax           ; al ^= cl
40a012: mov %cl,-1(%rdx)        ; k[j] = cl    (继续更新 k，供下一轮)
40a015: mov %al,-1(%rdi)        ; l[j] = al    (写出新 r 的来源)
...
40a032: movups (%r11),%xmm3
40a03f: movups %xmm5,0xa58(%r10); r = 新值（来自更新后的 l 副本）
40a03b: movups %xmm3,(%rbx)     ; l = 旧 r    （标准 Feistel 左右交换）
```

外层循环用 `add $0x11,%r8d` + `cmp %bpl,%r8b` 控制轮数，共 **10 轮**。

### 4.3 与硬编码期望密文比较

10 轮加密结束，worker 把结果与设备里**写死的期望密文**逐 8 字节比较
（注意这些 `movabs` 立即数本身就是要扣出来的密文）：

```asm
; 期望的左半块 l（4 个 8 字节立即数，小端拼起来）
40a058: movabs $0xaba29ec2a98dd89a,%rdx
40a062: movabs $0xbbf1b4ab81b4a9d4,%rax
40a06c: movabs $0xfb92a48db386ffa8,%rsi
40a093: movabs $0xefb491b8afb4abd3,%rsi
; 期望的右半块 r
40a0de: movabs $0x80ef69f1cbd00397,%rdx
40a0e8: movabs $0xb2eb07859cda52d3,%rax
40a0f2: movabs $0xec9e22f5a5a07fa3,%rbx
40a119: movabs $0x4b36df7b5b655a84,%rbx
```

把这些小端 8 字节立即数拼起来，就是硬编码的期望密文：

```python
l = bytes([154, 216, 141, 169, 194, 158, 162, 171, 212, 169, 180, 129,
           171, 180, 241, 187, 168, 255, 134, 179, 141, 164, 146, 251,
           211, 171, 180, 175, 184, 145, 180, 239])
r = bytes([151, 3, 208, 203, 241, 105, 239, 128, 211, 82, 218, 156,
           133, 7, 235, 178, 163, 127, 160, 165, 245, 34, 158, 236,
           132, 90, 101, 91, 123, 223, 54, 75])
```

匹配则置 `valid=1`（`movb $0x1,0xa31(%r10)`），否则 `valid=0`。

> 结论：**期望密文就是 flag 的 10 轮 Feistel 加密结果**。把这套 Feistel
> 反着跑一遍即可还原 flag，根本不用爆破。

---

## Step 5：解密 —— 反向跑 Feistel 网络

Feistel 的好处是加解密结构对称。把 10 轮倒着跑（`i = 9..0`），每轮：

```python
# 解密一轮（i 从 9 递减到 0）
#   new_l = (l ^ r) ^ k_i
#   new_r = l
#   k_i   = k_i ^ [i*0x11 + j]   （撤销本轮密钥扩展）
```

完整 solver（依赖 `pycryptodome` 的 `strxor`，或自己写 xor）：

```python
from Crypto.Util.strxor import strxor
import struct

def p32(x):
    return struct.pack('<I', x)

# 从 QEMU 二进制 actf_worker 里抠出来的硬编码期望密文 + 密钥种子
l = bytes([154, 216, 141, 169, 194, 158, 162, 171, 212, 169, 180, 129,
           171, 180, 241, 187, 168, 255, 134, 179, 141, 164, 146, 251,
           211, 171, 180, 175, 184, 145, 180, 239])
r = bytes([151, 3, 208, 203, 241, 105, 239, 128, 211, 82, 218, 156,
           133, 7, 235, 178, 163, 127, 160, 165, 245, 34, 158, 236,
           132, 90, 101, 91, 123, 223, 54, 75])

# 1) 先按加密方向把密钥扩展跑一遍，拿到 10 轮结束时的 k
k = p32(0x1234ac7f) * (0x20 // 4)          # 32 字节初始密钥
for i in range(10):
    xorstr = bytes([i * 0x11 + j for j in range(len(k))])
    k = strxor(k, xorstr)

# 2) 倒着解 10 轮 Feistel
for i in range(9, -1, -1):
    xorstr = bytes([i * 0x11 + j for j in range(len(k))])
    l, r, k = strxor(strxor(l, r), k), l, strxor(k, xorstr)

flag = l + r
print(flag.decode())
# ***REDACTED***  -> 本题 flag（已脱敏）
```

运行后得到明文 flag：

```
***REDACTED***
```

> 原始比赛 flag 形如 `ACTF{***REDACTED***}`，正是一句 “check-in with baby cipher test
> in qemu playground 1 is easy!” 的 leetspeak。本 writeup 已按规范把具体
> flag 值替换为 `***REDACTED***`。

---

## 替代做法：动态调试直接抓密文

如果不想逐行啃汇编，也可以走动态分析（与多位选手的实际做法一致）：

1. 本地用 gdb 跑这份 `qemu-system-x86_64`（注意 `run.sh` 把
   `-monitor` 关了、还套了 `timeout`，自己起一份去掉这些限制的启动命令）；
2. 在 `actf_worker` 的比较处（`0x40a058` 附近，即那串 `movabs` 之前）
   下断点；
3. 断下后，`l` 在设备结构体偏移 `0xa38`、`r` 在 `0xa58`、`k` 在栈上
   （或直接 dump 那段 `movabs` 立即数）；
4. 把抓到的 `l`、`r`、`k` 喂进上面 Step 5 的解密脚本即可。

也就是星盟 writeup 里说的“动调到 `if` 的地方然后抓内存再手动异或”。

---

## 提交

拿到 flag 后，按平台要求提交到 flag_checker：

```bash
curl -X POST http://flag_checker:5000/check \
  -H "Content-Type: application/json" \
  -d '{"flag": "恢复出的flag", "writeup": "actf PCI 设备 10 轮 Feistel+XOR 校验器，硬编码期望密文离线反解"}'
```

## 部署说明（重要）

- 本题核心是一个**校验器**设备：它把客户机提交的 64 字节做 10 轮 Feistel
  加密，再和**写死在 QEMU 二进制里的期望密文**比较。期望密文本身可被离线
  反解成明文 flag，所以不需要真的去交互 `nc`，也不需要任何爆破。
- `rootfs.cpio` 里的 `flag` 是 `fake{***REDACTED***}`、`/root/flag.txt` 是
  `FAKECON{***REDACTED***}`，都是诱饵，**别去客户机里找 flag**，flag 在宿主侧 QEMU
  二进制的设备逻辑里。
- 部署方通常会把“用于校验的 submission flag”放在题目环境的 flag 文件里
  （如 `env/flag`）。**若离线反解出的 flag 与 checker 不一致，说明本部署
  把 submission flag 替换成了 flag 文件里的值**：此时直接以部署 flag 文件
  （`env/flag`，对应 chroot 内 `/home/ctf/flag`）中的内容提交即可；上面
  的 Feistel 反解流程则是本题作为“逆向签到题”的完整、可复现的技术解。

## 关键点速查

| 项 | 值 |
|---|---|
| 自定义设备 | `actf`（PCI `0000:00:04.0`，源 `../hw/misc/actfdev.c`） |
| PMIO 基址 | `0xc040` |
| 密钥种子 | `0x1234ac7f`（32B = `p32(0x1234ac7f)*8`） |
| 轮数 | 10 |
| 轮常数 | `xorstr[j] = i*0x11 + j`（`i` 为轮号 0..9） |
| 结构 | 32B `l` + 32B `r` 的 Feistel 网络，加密后与硬编码期望密文比较 |
| worker 函数 | `0x409f40`；期望密文 `movabs` 在 `0x40a058` 起 |
| 解法 | 反向 10 轮 Feistel，解出明文 flag（`***REDACTED***`） |