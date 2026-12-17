# Golden Gate (`ugractf-2024-misc-goldengate`)

## 基础介绍
- **类别**：`misc` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Nah, this isn’t ssh, so what? We’ve been using telnet for years, there’s no reason to switch. Update on February 11, 00:25: The system administrator has updated the system configuration, but made a critical mistake. Can you find what went wrong?

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20102` → `target:1337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
