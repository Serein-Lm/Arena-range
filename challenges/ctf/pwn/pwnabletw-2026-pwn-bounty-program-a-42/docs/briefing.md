# Bounty Program α (`pwnabletw-2026-pwn-bounty-program-a-42`)

## 基础介绍
- **类别**：`pwn` | **难度段位**：`未定段`
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Only PPP got a bounty in HITCON CTF final 2019. :p

flag: /home/bounty_program/flag

nc chall.pwnable.tw 10208

bounty_program_alpha.tar.gz (/static/chall/bounty_program_alpha.tar.gz)

libc.so (/static/libc/libc-18292bd12d37bfaf58e8dded9db7f1f5da1192cb.so)

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20144` → `target:10208`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
