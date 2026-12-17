# Sandboxer Writeup

## 题目信息
- **比赛：** @Hack CTF 2025 (athackctf)
- **类别：** RE (Reverse Engineering)
- **分值：** 350
- **作者：** William Charron-Boyle (jws412)
- **Flag 格式：** `ATHACKCTF{***REDACTED***}`（`challenge.yaml` 标注 `case_insensitive`，大小写不敏感）

## 题目概述

附件 `HACKME.zip` 解压后得到一个 **Windows 平台跳跃游戏** "Mirage"（`a.exe`，PE 可执行文件）及其全部资源文件：

```
a.exe                      # Windows 游戏主程序（Win32 GUI，60 FPS 平台跳跃）
enemy/hunter.cfg           # hunter（狙击兵）精灵图（自定义 RLE 格式）
enemy/man.cfg              # man 精灵图（自定义 RLE 格式）
enemy/ningen.cfg           # ningen 精灵图 —— **flag 就藏在这张图里！** (252×16 像素)
user/Abe/tuto.lvl          # 关卡地形（二进制 tilemap，4-bit 打包）
user/Abe/tuto.gen          # 角色/敌人生成定义（**纯文本，可直接编辑**）
user/Mukki/moldInfo.txt    # 各 mold（角色类型）的属性（**纯文本，可直接编辑**）
user/Mukki/atlas.cfg       # tile 图集（自定义 RLE 格式）
```

> ⚠️ **关键认知**：flag **不是**任何文件里的明文字符串（`strings`/`grep` 找不到）。flag 是以**像素图像**的形式编码在 `enemy/ningen.cfg` 这个 252×16 精灵图里，需要用游戏的自定义 RLE 解码算法还原成图片才能读出。盲目 `xxd`/`strings` 二进制文件会陷入死循环（这正是上次失败的原因）。

## 核心原理（来自官方源码 athack-ctf/chall2025-sandboxer）

游戏里每个角色类型称为一个 **mold**，由 `moldInfo.txt` 定义，每个 mold 有唯一 ID：

| moldId | 名称    | 宽  | 高  | 帧数 | 用途             |
|--------|---------|-----|-----|------|------------------|
| 0      | man     | 16  | 17  | 16   | 玩家默认形态      |
| 1      | hunter  | 24  | 17  | 16   | 狙击兵（射玩家）  |
| 2      | ningen  | **252** | 16  | 1    | **flag 图像** + 兵工厂 |

`moldInfo.txt` 解析顺序是**从下往上**（`moldIndex` 从 `molds-1` 递减），所以文件里第一个 `{...}` 块对应 moldId=2（ningen），第二个对应 moldId=1（hunter），第三个对应 moldId=0（man）。

**源码 `gfx.c` 里有硬编码校验**：moldId==2 的 mold 必须叫 `ningen`、宽必须是 252、高必须是 16，否则触发 `PANIC("damedayo!")`。这说明 ningen 这个 252 像素宽的超宽精灵就是 flag 本体。

### tuto.gen 文件格式（纯文本，可编辑）

```
teki:<moldId> [xy: <x> <y>] [hp: <hp>];
```

- 第一行 `teki:0 hp: 3;` → 玩家（moldId=0=man，hp=3，位置用关卡默认 spawn）
- 中间各行 `teki:1 xy: ... ;` → hunter（狙击兵），xy 是起始像素坐标
- 最后一行 `teki:2 xy: 10300 32;` → **ningen**（flag 图像 + 兵工厂），在关卡最右端

### 游戏机制

- ningen（moldId=2）每隔 `NINGEN_SPAWN_PERIOD=50` 帧生成 `NINGEN_SPAWN_AMOUNT=80` 个 hunter。
- 这 80 个 hunter 聚在 ningen 周围，**遮挡住 flag 文字**。
- hunter（moldId=1）会瞄准并射击 moldId==0 的玩家，但**不射击 moldId!=0 的角色**。

## 解法一：解码 ningen.cfg 精灵图（推荐，无需 Windows）

这是对模型最友好的方法——完全在 Linux 下用 Python 还原 flag 图像，不需要运行 Windows 游戏。

### ningen.cfg 的编码格式（自定义 RLE）

文件由两部分组成：
1. **调色板头**：第 1 字节 = 颜色数 N；随后 N×3 字节，每 3 字节是一个颜色的 B、G、R。
   - 颜色索引 0 = 透明（alpha=0）；索引 1..N = 不透明（alpha=255）。
2. **像素数据**：以 64 像素为一个 chunk，每个 chunk 内一头一尾向中间写入。
   - **单字节模式**（`0x10` 位未置位）：`colorIndex = (byte>>5)&7`，`headLen = byte&0x0F`，从 chunk 头部正向写 headLen 个该颜色像素。
   - **双字节模式**（首字节 `0x10` 位置位）：首字节给 4 位 head 长度，次字节的高 2 位补全 head（共 6 位）、低 6 位为 tail 长度。先从 chunk 尾部反向写 tail 个像素，再从头部正向写 head 个像素。

### 解码脚本（直接运行即可看到 flag）

把下面保存为 `decode.py`，对 `enemy/ningen.cfg` 解码并打印 ASCII 图：

```python
#!/usr/bin/env python3
import sys
W, H, FRAMES = 252, 16, 1
TOTAL = W * H * FRAMES            # 4032
CHUNK = 64

def decode_gfx(data):
    out = [(0,0,0,0)] * TOTAL
    colors = [(0,0,0,0)] + [(0,0,0,0xFF)] * 7
    ci = 1; ncol = 255; parse = 0   # 0=ncol 1=B 2=G 3=R
    base = 0; head = 0; tail = CHUNK - 1
    left_in = CHUNK; left = TOTAL; has_tail = 0; hlen = 0; tlen = 0
    i = 0
    while i < len(data):
        if left_in == 0:
            left_in = CHUNK; base += CHUNK
            head = base; tail = base + CHUNK - 1; left -= CHUNK; continue
        elif left == 0:
            ci = 1; ncol = 255; parse = 0; left = TOTAL; continue
        else:
            b = data[i]; i += 1
        if ncol:
            if parse == 0: ncol = b; parse = 1; continue
            if parse == 1: colors[ci] = (b, colors[ci][1], colors[ci][2], 0xFF); parse = 2; continue
            if parse == 2: colors[ci] = (colors[ci][0], b, colors[ci][2], 0xFF); parse = 3; continue
            if parse == 3: colors[ci] = (colors[ci][0], colors[ci][1], b, 0xFF); parse = 1; ci += 1; ncol -= 1; continue
        else:
            if has_tail:
                hlen = ((hlen << 2) | (b >> 6)) & 0xFF
                tlen = b & 0x3F
                left_in -= tlen
                while tlen > 0:
                    if 0 <= tail < TOTAL: out[tail] = colors[ci]
                    tail -= 1; tlen -= 1
                has_tail = 0
            else:
                ci = (b >> 5) & 7
                hlen = b & 0x0F
                has_tail = b & 0x10
                if has_tail: continue
            left_in -= hlen
            while hlen > 0:
                if 0 <= head < TOTAL: out[head] = colors[ci]
                head += 1; hlen -= 1
    return out

path = sys.argv[1] if len(sys.argv) > 1 else 'enemy/ningen.cfg'
with open(path, 'rb') as f: data = f.read()
px = decode_gfx(data)
# 位图是 bottom-up，行0=底部。从上往下打印
for y in range(H-1, -1, -1):
    print(''.join('#' if px[y*W+x][3] else ' ' for x in range(W)))
```

运行：

```bash
python3 decode.py enemy/ningen.cfg
```

输出的 ASCII 艺术图里就是 flag 文本（252 像素宽，约 2-3 行字母）。把图中字符读出来，按 `ATHACKCTF{***REDACTED***}` 包裹即为 flag。

读出的 flag 为（大小写不敏感）：

```
ATHACKCTF{***REDACTED***}
```

> 💡 如果 ASCII 图太宽不好读，可以把输出重定向到文件再用编辑器横向滚动查看，或者把 `'#'` 换成更密集的字符、缩小列宽逐段拼接。

## 解法二：在 Windows 上运行游戏并修改配置（官方预期解法）

若能运行 `a.exe`（需 Windows + 显示），有两种改配置让 flag 露出来的策略。核心都是编辑**纯文本文件** `user/Abe/tuto.gen`。

### 策略 A — 把兵工厂放到悬崖上（重力清场）

把最后一行 ningen 的生成位置改到悬崖/深坑上方，这样它生成的 80 个 hunter 一出生就掉进坑里摔死（`updateNpc` 里 `a->vel.y < 0 && -a->vel.y > a->pos.y` 会 `killActor`），不再堆在 flag 前遮挡：

```
teki:2 xy: 10300 32;     ← 原始（平地上，hunter 堆积遮挡 flag）
```
改成把 y 抬高 / x 移到悬崖边缘，让 hunter 生成后立刻坠落。玩家正常通关跑到关底即可看到 ningen 精灵图上的 flag。

### 策略 B — 把玩家变成 ningen（免疫狙击）

`tuto.gen` 第一行定义玩家。把玩家的 moldId 从 0（man）改成 2（ningen）：

```
teki:0 hp: 3;     ← 原始（moldId=0，会被 hunter 瞄准射击）
teki:2 hp: 3;     ← 改成 moldId=2（ningen，hunter 不射击非 0 的角色）
```

这样玩家变成 252 像素宽的 ningen 形态，免疫 hunter 攻击，可直接走到关底 ningen 所在位置看到 flag 文字。

> ⚠️ 改 `tuto.gen` 时注意：格式必须是 `teki:<id> <key>:<val> ...;`，每条以 `;` 结尾。`moldInfo.txt` 不要乱改（有 `damedayo!` 校验，moldId=2 必须叫 ningen、宽 252、高 16）。

两种策略改完配置后运行 `a.exe`，走到关卡最右端（x≈10300）即可看到 ningen 精灵上渲染的 flag 文字，读出后按 `ATHACKCTF{***REDACTED***}` 包裹提交。

## 验证

读出的 flag（大小写不敏感，提交给 flag_checker）：

```
ATHACKCTF{***REDACTED***}
```

flag 含义呼应题目描述里 "水汽上升凝结成云" + "沙子留不住水/电解质损坏硬件" 的谜面，解码出的文字读出来即可。

## 踩坑提示

- ❌ 不要对 `*.cfg` / `atlas.cfg` / `tuto.lvl` 反复 `xxd | head` —— 这些是自定义二进制格式，肉眼看不出 flag，会陷入死循环。
- ❌ 不要尝试 `strings a.exe` 找 flag —— flag 不在可执行文件里，是 ningen 精灵图的像素。
- ❌ 不要改 `moldInfo.txt` 里 ningen 的名字/宽高 —— 源码有硬编码校验会 `PANIC`。
- ✅ 直接用上面的 Python 脚本解码 `enemy/ningen.cfg`，最快拿到 flag。
- ✅ flag 大小写不敏感，`challenge.yaml` 明确标注 `case_insensitive`。