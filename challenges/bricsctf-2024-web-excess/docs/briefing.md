# Excess (`bricsctf-2024-web-excess`)

## 基础介绍
- **类别**：`web` | **难度段位**：`未定段`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Untrust Us. Web app with admin bot that creates a message containing the flag.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20139` → `target:31337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
