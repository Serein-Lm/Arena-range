# ropot (`bamboofoxctf-2021-pwn-ropot`)

## 基础介绍
- **类别**：`pwn` | **难度段位**：`青铜`（难度权重 `0.8`，基础分 `100`，加权满分 `80.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

A ROP (robot) challenge served over xinetd on TCP port 10101. The program forks a child that closes stdio, installs a seccomp filter (only read/write/rt_sigreturn/exit/exit_group allowed) and pivots the stack to a user-supplied ROP chain. The child (your ROP chain) must drive a robot around a 100x100 grid via pipes to chase down a randomly-wandering outlaw; catching it clears the mission and prints a token (the flag). Full source ropot.c is provided.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20013` → `target:10101`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
