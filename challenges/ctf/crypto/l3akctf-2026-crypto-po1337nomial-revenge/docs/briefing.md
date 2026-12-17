# po1337nomial-revenge (`l3akctf-2026-crypto-po1337nomial-revenge`)

## 基础介绍
- **类别**：`crypto` | **难度段位**：`青铜`（难度权重 `0.8`，基础分 `100`，加权满分 `80.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Based on po1337nomial from Crew CTF 2025.

> [!CONNECTION]
> ncat --ssl po1337nomial-revenge.instances.ctf.l3ak.team 1337

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20081` → `target:1337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
