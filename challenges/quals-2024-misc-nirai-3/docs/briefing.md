# Nirai 3 (`quals-2024-misc-nirai-3`)

## 基础介绍
- **类别**：`misc` | **难度段位**：`未定段`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Unfortunately, you are stuck in 2016... More IP addresses for you to investigate: 198.58.97.108, 45.33.90.133, and 172.233.129.94. Obtain a flag as the proof of your investigation! The flag is split into three chunks across three nirai-py P2P nodes.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20133` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
