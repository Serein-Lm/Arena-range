# ezv8 revenge (`bi0sctf-2024-pwn-ezv8-revenge`)

## 基础介绍
- **类别**：`pwn` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Looks like we have some reliability issues here; what could possibly go wrong? After getting a shell, run /catflag to get the flag.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20024` → `target:5555`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
