# S4nct1m0ny (`bi0sctf-2025-forensics-s4nct1m0ny`)

## 基础介绍
- **类别**：`forensics` | **难度段位**：`未定段`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Peter Parker's laptop was tampered with after being sent in for service. His Spider-Sense tingled — someone had compromised it. Help Peter analyse the compromised system.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20116` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
