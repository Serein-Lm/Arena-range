# lab9 (`bi0sctf-2020-pwn-lab9`)

## 基础介绍
- **类别**：`pwn` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

A kernel exploitation (pwn) challenge. Provides a Linux kernel image (bzImage), root filesystem (rootfs.img), and QEMU launch script. A custom kernel module (/mod.ko) is loaded in the VM with /dev/mod device. Flag at /flag is root-only. Players must exploit the kernel module to escalate privileges.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20022` → `target:1337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
