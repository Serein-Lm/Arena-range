# Explore the Cave (`uiuctf-2026-web-explore-the-cave`)

## 基础介绍
- **类别**：`web` | **难度段位**：`未定段`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

A beast once guarded this cave, but the treasure inventory is still hiding
something legendary. Can you find the blue ocarina?

Instancer: https://explore-cave-sql.chal.uiuc.tf/

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20136` → `target:443`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
