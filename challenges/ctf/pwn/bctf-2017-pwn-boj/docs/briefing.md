# BOJ (`bctf-2017-pwn-boj`)

## 基础介绍
- **类别**：`pwn` | **难度段位**：`黄金`（难度权重 `1.2`，基础分 `100`，加权满分 `120.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Blue-Lotus Online Judge — an online judge system where you can submit C code to be compiled and run inside a sandbox. The sandbox uses chroot, seccomp (via scf.so), and other isolation mechanisms. Your goal is to escape the sandbox and read the flag at /flag.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20019` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
