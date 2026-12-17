# omnibius Writeup

## 题目信息
- 比赛：x3CTF 2025 (feat. mvm) 2025
- 类别：misc
- 分值：300
- 作者：rebane2001
- Flag 格式：`x3c{***REDACTED***}`

## 题目描述

> I found an old game cartridge for an obscure video game console at a yard sale. I don't have the console, but I found a PDF online describing the hardware. Could you help me get the game running?

题目给出两个文件：
- `dump.rom` — 一个 3716 字节的 ROM dump
- `519814-omnibious-pocket-computer-rev1-0.pdf` — 描述 "Omnibius Pocket Computer" 硬件的参考手册

题目名 "omnibius" 是对电子游戏都市传说 "Polybius" 的致敬。"Sinnesloschen Inc."（出现在 PDF 版权声明中）正是 Polybius 传说中制造那台神秘街机的公司名。

## 解题流程

### 第一步：理解硬件 — 阅读 PDF

PDF 是一份扫描文档（纯图片，无文字层），需要 OCR 提取内容。关键信息如下：

**DRM 系统**：ROM 数据使用一个 **16-bit 密钥**进行加密/混淆。ROM 在加载到内存前必须先解扰。每个解扰后的 ROM 都包含一条 ASCII 版权声明作为防盗版水印。

**CPU 指令集**（只有 5 条指令！）：
| 助记符 | 说明 |
|--------|------|
| HLT | 停机 |
| SCREEN | 输出屏幕图形 |
| NOTE | 播放 MIDI 音符 |
| XOR | 异或（寄存器/内存间） |
| XORV | 异或立即数到寄存器 |

**寄存器**：
- `IP` — 指令指针，从 0 开始，指向 MEM 中的偏移
- `REG_A` — 16 位寄存器
- `REG_B` — 16 位寄存器

**REG_OR_ADDR 编码**（操作数寻址模式）：
| 编码 | 含义 |
|------|------|
| 00 | REG_A |
| 01 | REG_B |
| 10 | MEM[REG_A]（读写 16 位/2 字节） |
| 11 | MEM[REG_B] |

**内存**：16kB RAM，按 8 位编址。ROM 在执行前拷贝到 MEM 地址 0。ROM 大小有 2kB/4kB/8kB/16kB。

**SCREEN 模式**：
| Mode | 名称 | 尺寸 | 内存消耗 |
|------|------|------|----------|
| 00 | Bitplane 64x64 | 64×64 | 512 字节 |
| 01 | Tiled 64x64 | 64×64 | 512 字节 |
| 10 | Bitplane 128x128 | 128×128 | 2048 字节 |
| 11 | Tiled 128x128 | 128×128 | 2048 字节 |

Tiled 模式：每次读取 16 位作为一个 4×4 像素 tile，水平优先排列。

### 第二步：破解 DRM — 发现 XOR 密钥

PDF 提到加密使用 "secret 16-bit key"，但实际的解扰方法需要从数据中推断。

**关键发现**：ROM 中偏移 0x0C20–0x0C80 处有一段明文 ASCII 文本 `SinneslöschenInc`（16 字节，其中 `ö` 为 Latin-1 编码 `0xF6`），重复了 6 次。

测试假设：**整个 ROM 与重复的 `SinneslöschenInc` 字符串进行 XOR**（即 copyright padding XOR program data）。

验证方法：将 ROM 每个字节与 `SinneslöschenInc` 的对应位置（`i % 16`）做 XOR，检查版权块是否变为全零：

```python
copyright_str = b"Sinnesl\xf6schenInc"  # 16 bytes
dec = bytes(rom[i] ^ copyright_str[i % 16] for i in range(len(rom)))
# 0x0C20–0x0C80 处全部为 0x00 — 假设正确！
```

解扰后的 ROM 结构：
- `0x0000–0x0999`：程序指令（XOR/XORV 操作，用于在内存中构建图形数据）
- `0x099A`：SCREEN 指令（Tiled 128x128 模式）
- `0x099B–0x0A9B`：NOTE 和 XOR 操作（音频设置）
- `0x0A9B`：HLT（停机）
- `0x0A9E–0x0C12`：ASCII 版权/许可声明文本
- `0x0C20–0x0C80`：全零（原版权 padding 区域）

版权文本内容：
```
Copyright (C) Sinneslöschen Inc. 2025
THIS SOFTWARE AND ITS COPYRIGHTS ARE OWNED BY Sinneslöschen Inc. ...
```

### 第三步：理解指令编码

通过分析解扰后的 ROM 数据，确认指令编码格式：

**8 位指令**（字节值 0x00–0x3F，即 bit 7 = 0）：
```
格式：00 OP AA BB  (MSB first)
  bits 7-6 = 00 (8-bit instruction marker)
  bits 5-4 = OP (00=HLT, 01=SCREEN, 10=NOTE, 11=XOR)
  bits 3-2 = AA (operand 1: Target/Address)
  bits 1-0 = BB (operand 2: Source/Mode)
```

**16 位 XORV 指令**（字节值 0x80–0xFF，即 bit 7 = 1）：
```
格式：1 A BBBBBB  +  BBBBBBBB  (16 bits total)
  bit 7 = 1 (16-bit instruction marker)
  bit 6 = A (0=REG_A, 1=REG_B)
  bits 5-0 = 高 6 位 of 14-bit literal
  next byte = 低 8 位 of 14-bit literal
  操作：REG ^= literal (14-bit)
```

示例验证：`0xCC 0x84` → XORV REG_B, literal = (0x0C << 8) | 0x84 = 0x0C84 = 3204。

### 第四步：编写模拟器并运行 ROM

程序逻辑分析：
1. `XOR REG_A, REG_A` → REG_A = 0（清零）
2. `XOR REG_B, REG_B` → REG_B = 0（清零）
3. `XORV REG_B, 0x0C84` → REG_B = 0x0C84（源数据基址）
4. `XORV REG_A, 0x2000` → REG_A = 0x2000（目标图形缓冲区基址）
5. 循环：通过 XORV 递增修改 REG_A/REG_B 地址，然后 `XOR MEM[REG_A], MEM[REG_B]` 将源数据拷贝到图形缓冲区
   - 目标地址从 0x2000 开始，每次 +2（16 位操作）
   - 源地址在 ROM 数据区各处跳转
6. `SCREEN addr=REG_B, mode=Tiled128` → 从 0x2000 输出 2048 字节图形
7. 后续 NOTE/XOR 操作设置音频
8. `HLT` 停机

完整模拟器代码：

```python
#!/usr/bin/env python3
"""Omnibius Pocket Computer emulator — solves the omnibius challenge."""

# Step 1: Unscramble the ROM (XOR with repeating copyright padding)
with open("dump.rom", "rb") as f:
    rom_data = f.read()

copyright_str = b"Sinnesl\xf6schenInc"  # 16-byte key
unscrambled = bytes(rom_data[i] ^ copyright_str[i % 16] for i in range(len(rom_data)))

# Step 2: Load into 16kB RAM
RAM_SIZE = 16384
mem = bytearray(RAM_SIZE)
for i in range(len(unscrambled)):
    mem[i] = unscrambled[i]

# Step 3: Emulate the CPU
reg_a = 0  # 16-bit register A
reg_b = 0  # 16-bit register B
ip = 0     # instruction pointer
screen_data = None

def read_mem16(addr):
    """Read 16-bit value from memory (little-endian)."""
    addr &= 0xFFFF
    if addr + 1 >= RAM_SIZE:
        return 0
    return mem[addr] | (mem[addr + 1] << 8)

def write_mem16(addr, val):
    """Write 16-bit value to memory (little-endian)."""
    addr &= 0xFFFF
    if addr + 1 >= RAM_SIZE:
        return
    mem[addr] = val & 0xFF
    mem[addr + 1] = (val >> 8) & 0xFF

def get_operand(op):
    if op == 0: return reg_a
    elif op == 1: return reg_b
    elif op == 2: return read_mem16(reg_a)
    elif op == 3: return read_mem16(reg_b)

def set_operand(op, val):
    global reg_a, reg_b
    if op == 0: reg_a = val
    elif op == 1: reg_b = val
    elif op == 2: write_mem16(reg_a, val)
    elif op == 3: write_mem16(reg_b, val)

step = 0
while ip < len(unscrambled) and step < 100000:
    b = mem[ip]
    if b < 0x40:  # 8-bit instruction
        opcode = (b >> 4) & 0x03
        a_op = (b >> 2) & 0x03
        b_op = b & 0x03
        ip += 1
        if opcode == 0:  # HLT
            break
        elif opcode == 1:  # SCREEN
            mode = b_op
            screen_addr = get_operand(a_op)
            size = 2048 if mode >= 2 else 512
            screen_data = bytes(mem[(screen_addr + i) % RAM_SIZE] for i in range(size))
        elif opcode == 3:  # XOR
            target = get_operand(a_op)
            source = get_operand(b_op)
            set_operand(a_op, target ^ source)
        # NOTE (opcode 2): no-op for flag extraction
    elif b >= 0x80:  # 16-bit XORV
        reg_bit = (b >> 6) & 1
        lit_hi = b & 0x3F
        lit_lo = mem[ip + 1] if ip + 1 < len(unscrambled) else 0
        literal = (lit_hi << 8) | lit_lo  # 14-bit literal
        ip += 2
        if reg_bit == 0: reg_a ^= literal
        else: reg_b ^= literal
    else:
        ip += 1
    step += 1

# Step 4: Render the screen output
# Tiled 128x128 mode: 1024 tiles of 4x4 pixels, each tile = 16-bit word (big-endian)
# Row-major pixel order within tiles, LSB = leftmost pixel
WIDTH, HEIGHT = 128, 128
pixels = [[0]*WIDTH for _ in range(HEIGHT)]
for tile_idx in range(1024):
    # Big-endian 16-bit word
    word = (screen_data[tile_idx*2] << 8) | screen_data[tile_idx*2+1]
    tile_x = (tile_idx % 32) * 4
    tile_y = (tile_idx // 32) * 4
    for bit in range(16):
        px = tile_x + (bit % 4)   # row-major: bit%4 = column
        py = tile_y + (bit // 4)  #           bit//4 = row
        if px < WIDTH and py < HEIGHT:
            pixels[py][px] = (word >> bit) & 1  # LSB = leftmost

# Print as ASCII art
for row in pixels:
    print(''.join('#' if p else ' ' for p in row))
```

### 第五步：读取屏幕输出获取 Flag

屏幕显示 128×128 像素的黑白图像，包含：
- 顶部和底部的装饰边框
- 两侧的锯齿装饰图案
- 大字 "x3" 标题（像素艺术）
- "Here's ur flag:" 提示文字
- Flag 文本

通过 OCR 或肉眼读图可识别出屏幕上的文字：

```
x3 CTF

Here's ur flag:

***REDACTED***
```

Flag: `***REDACTED***`

## 解题要点总结

1. **PDF 是图片扫描**：需要 OCR 提取硬件规格信息
2. **DRM 破解**：ROM 与重复的 16 字节版权字符串 `SinneslöschenInc`（`ö` = `0xF6`）XOR 即可解扰；"16-bit key" 实际指 16 字节的版权 padding
3. **指令编码**：
   - bit 7 = 0 → 8 位指令（HLT/SCREEN/NOTE/XOR）
   - bit 7 = 1 → 16 位 XORV 指令（bit 6 = 寄存器选择，bits 5-0 + 下一个字节 = 14 位立即数）
4. **程序逻辑**：使用 XORV 设置地址，XOR MEM 操作从 ROM 数据区拷贝图形到 0x2000 缓冲区，然后 SCREEN 显示
5. **Tile 渲染**：大端 16 位字，行优先像素排列，LSB = 最左像素
6. **Flag 就在屏幕上**：程序运行后屏幕显示 flag 文本

## 工具/命令

```bash
# OCR 提取 PDF 内容（PDF 是扫描图片）
python3 -c "
import pymupdf
doc = pymupdf.open('519814-omnibious-pocket-computer-rev1-0.pdf')
for i, page in enumerate(doc):
    pix = page.get_pixmap(matrix=pymupdf.Matrix(3, 3))
    pix.save(f'/tmp/page_{***REDACTED***}.png')
"
tesseract /tmp/page_0.png /tmp/ocr_p0
tesseract /tmp/page_1.png /tmp/ocr_p1

# 运行模拟器
python3 solve.py
```