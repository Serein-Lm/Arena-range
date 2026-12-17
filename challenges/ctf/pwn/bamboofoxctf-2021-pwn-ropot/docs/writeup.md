# ropot Writeup

## 题目信息
- 比赛：BambooFox CTF 2021
- 类别：pwn, linux, rop, seccomp
- 分值：unknown
- 作者：Lys

## 解题思路
源码 `ropot.c`（随题发布）完整揭示了逻辑：

- `main` 创建两对 `pipe2` 管道后 `fork`。
- 父进程（"monitor"）：随机放置 robot 与 outlaw，循环 1000 轮：从管道读子进程
  命令——`S` 返回 robot/outlaw 坐标；`M`+方向(`A/D/W/S`)移动 robot，越界则
  `Failed`；`G` 放弃。每轮末 outlaw 随机游走。robot 追上 outlaw 即
  `Mission cleared!` 并打印 token（即 flag）。
- 子进程：`mmap` 一块页对齐缓冲，打印 `Gift1`(ropchain 地址) 与 `Gift2`(main 地址)
  作为 leak，`fgets` 读取用户 ROP 链（0x8e0 字节），随后关闭 stdio、装 seccomp
  （仅 `read/write/rt_sigreturn/exit/exit_group`），最后栈迁移到 ROP 链并 `ret`。

利用思路：ROP 链运行在 seccomp 沙箱中，只能用 `read/write`，且 stdio 已关闭，
因此所有交互必须经父进程管道进行。需要在 ROP 链中实现：从管道 `read` 父进程发来
的 `S` 状态包解析坐标，计算 robot→outlaw 的下一步方向，再 `write` `M<dir>` 到
管道驱动 robot 追逐 outlaw；命中即触发父进程 `Mission cleared!` 输出 flag。

关键点：seccomp 禁止 `open`，故无法直接读 flag 文件，flag 只能由父进程在通关后
打印的 token 获得。

## 解题脚本
无（题目附带的 `ropot.c` 即为最完整的参考资料）。