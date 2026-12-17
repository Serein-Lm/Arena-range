# Free RAM (`bkctf-2026-reverse-free-ram`)

## 基础介绍
- **类别**：`reverse` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

RAM is so expensive nowadays, so I thought I could download some for free on the internet. But now my rev challenge is corrupted! :(

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20029` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
