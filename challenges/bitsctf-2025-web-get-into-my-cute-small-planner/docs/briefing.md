# Get into my Cute Small Planner (`bitsctf-2025-web-get-into-my-cute-small-planner`)

## 基础介绍
- **类别**：`web` | **难度段位**：`黄金`（难度权重 `1.2`，基础分 `100`，加权满分 `120.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Get into my Cute Small Planner

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20025` → `target:3000`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
