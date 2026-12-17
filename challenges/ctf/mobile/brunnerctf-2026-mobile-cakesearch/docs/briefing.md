# CakeSearch (`brunnerctf-2026-mobile-cakesearch`)

## 基础介绍
- **类别**：`mobile` | **难度段位**：`未定段`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Brunnerne Inc. has made their own job post board, which shows all available job postings for you to apply to! Or at least some of them...

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20044` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
