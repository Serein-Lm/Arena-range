# MBR Shenanigans Writeup

## 题目信息
- 比赛：EHAX CTF 2025
- 类别：forensics（实质是 16 位实模式 bootloader 调试 / 低层逆向）
- 分值：hard
- 作者：anonimbus
- 题目描述：`Welcome to EHAX bootloader.`
- 附件：一个名为 `file` 的文件

## 0. 附件识别

附件 `file` 大小仅 **4096 字节（8 个 512 字节扇区）**，是一张**原始软盘镜像（raw floppy disk image）**，不带任何文件系统。

关键特征：
- 偏移 `0x1FE` 处是 `55 AA` —— 标准 MBR/启动扇区魔数，说明该扇区可被 BIOS 引导。
- 扇区 1（`0x000`–`0x1FF`）即**启动扇区**，会被 BIOS 加载到物理地址 `0x7C00` 执行。
- 第 0 字节 `EA 05 7C 00 00` 是 `ljmp 0x0000:0x7C05`（远跳转，用来把 `CS` 归零）。

整个镜像里**找不到明文 flag**（flag 前缀、`flag` 等关键字均不存在）。banner 字符串 `Welcome to the EHAX Bootloader! Vibe along~` 位于偏移 `0xDAE`，但 flag 本身是由运行时**解压后的第二阶段代码**动态生成/打印的。因此纯静态翻字符串拿不到 flag，需要动态分析。

## 1. 启动扇区逻辑（静态分析）

对扇区 1（`0x7C00` 起）做 16 位反汇编，可以看到它做了三件事：

1. **建栈**：`cli; xor ax,ax; mov ss,ax; mov sp,0x7bf0; sti`。
2. **读盘**：用 `INT 13h, AH=02h` 从 2 扇区开始把后续扇区读到 `0x1000:0x0000`：
   ```
   mov ax, 0x208   ; AH=02 读扇区, AL=08 读 8 个扇区
   mov cx, 2       ; 柱面 0, 起始扇区 2
   mov dh, 0       ; 磁头 0
   xor bx, bx      ; ES:BX = 0x1000:0x0000
   int 0x13
   ```
   即把镜像中 `0x200` 之后的内容加载到段 `0x1000`。
3. **解压并跳转**：把 `DS=0x1000`（压缩源）、`ES=0x2000`（解压目标），跑一个 **LZ77/RLE 风格的流式解压器**：
   - 源索引 `SI` 从 0 增长，当 `SI >= 0xBDB` 时结束；
   - 字节 `>= 0x80`：`& 0x7F` 作为长度，逐字节原样拷贝（字面量 run）；
   - 字节 `< 0x80`：后跟两字节组成 `(count<<8)|offset`，再取一字节 `length`，从**已解压输出缓冲区** `0x2000:offset` 处回拷 `length` 字节（LZ77 回溯引用）。
   解压完成后：`mov ax,0x2000; mov ds,ax; mov es,ax; ljmp 0x2000:0`。

也就是说，**真正的 bootloader 程序被压缩存在镜像里**，只有运行时才会被还原到 `0x2000:0` 并执行。想纯静态看第二阶段代码，得先自己复刻这个解压器——这正是题目"hard"且推荐用模拟器+调试器的原因。

## 2. 解题思路（动态分析：QEMU + GDB 实模式调试）

核心思想：在 QEMU 里引导这张软盘，用 GDB 远程调试 16 位实模式代码，观察并干预寄存器，让 bootloader 走到打印 flag 的分支。

### 2.1 用 QEMU 启动并冻结 CPU
```bash
qemu-system-i386 -fda disk.img -s -S &
```
- `-fda disk.img`：把 `file` 当作 A 驱软盘引导（也可写成
  `qemu-system-x86_64 -drive "file=file,format=raw,if=floppy" -boot a -m 1024 -gdb tcp::1234 -S`）。
- `-s`：在本机 `localhost:1234` 开 GDB stub（等价于 `-gdb tcp::1234`）。
- `-S`：启动即冻结 CPU，等 GDB 连上再开始执行。

### 2.2 用 GDB 连接（16 位实模式）
题目作者提供了两个辅助文件（在官方仓库 `forensics/MBR_Shenanigans/admin/` 下）：
- `gdb_init_real_mode.txt`：把 GDB 配置成 **i8086 实模式**，并定义了 `context` 命令，每次停下都打印 栈 / DS:SI / ES:DI / 寄存器 / 反汇编，还能正确显示 16 位寄存器（`AX BX CX DX ...`）。
- `target.xml`：target description，声明 `<architecture>i8086</architecture>` 并 include `i386-32bit.xml`。

连接命令：
```bash
gdb -ix gdb_init_real_mode.txt \
    -ex 'set tdesc filename target.xml' \
    -ex 'target remote localhost:1234'
```
连上后提示符变为 `real-mode-gdb$`。

### 2.3 运行并观察 `BX`
```
(gdb) c           # continue，让启动扇区解压并跳到 0x2000:0 执行第二阶段
```
屏幕上会出现 banner 和一段**从右向左移动的字符动画**。在动画循环中，实模式调试脚本的 `context` 输出会显示寄存器；注意观察 **`BX`**——动画驱动下 `BX` 会取到魔法值 **`0xCAFE`**。这个 `0xCAFE` 就是 bootloader 用来"解锁" flag 的关键判定值（成功路径要求 `BX == 0xCAFE`；否则不打印 flag）。

### 2.4 中断、设值、继续
在动画运行中按 `Ctrl-C` 中断，然后把 `BX` 强行设成 `0xCAFE` 再继续：
```
^C
Program received signal SIGINT, Interrupt.
(gdb) set $bx = 0xCAFE
(gdb) c
```
`BX == 0xCAFE` 命中成功分支后，第二阶段代码在模拟器屏幕上打印出 flag。

> 备注：如果中断时 `BX` 已经是 `0xCAFE` 但没出 flag，通常是因为中断点落在判定**之后**。把 `BX` 设好后 `continue`，让它再次走到判定处即可；必要时可 `nexti` 单步观察，或用 `context` 确认 `BX` 在判定点确实是 `0xCAFE`。

## 3. 关键技术点小结
- **16 位实模式 bootloader 调试**：BIOS 把 512 字节启动扇区加载到 `0x7C00`，代码用 `INT 13h` 自举后续扇区。
- **运行时解压**：第二阶段是 LZ77/RLE 压缩载荷，静态翻不到 flag，必须让它在内存里展开。
- **GDB 实模式支持**：用 `gdb_init_real_mode.txt` + `target.xml`（`architecture=i8086`），GDB 才能正确反汇编 16 位代码并显示段寄存器。
- **魔法值 `0xCAFE`**：bootloader 的成功分支要求 `BX == 0xCAFE`，手动 `set $bx = 0xCAFE` 后继续即可触发 flag 打印。

## Flag
***REDACTED***