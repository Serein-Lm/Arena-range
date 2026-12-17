# Seaseasea (`bkiscctf-2026-crypto-seaseasea`)

## 基础介绍
- **类别**：`crypto` | **难度段位**：`白银`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

All I can see is sea, sea, and sea in cee.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20032` → `target:63636`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
