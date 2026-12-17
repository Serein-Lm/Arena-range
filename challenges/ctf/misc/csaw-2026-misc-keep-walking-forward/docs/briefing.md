# Keep Walking Forward (`csaw-2026-misc-keep-walking-forward`)

## 基础介绍
- **类别**：`misc` | **难度段位**：`青铜`（难度权重 `0.8`，基础分 `100`，加权满分 `80.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Security pushed a GPO that disabled access to PowerShell after some recent cases of "misuse". A new hire wrote a utility for checking Windows binary versions and uploaded it to the internal CDN. However, endpoints are now generating traffic to suspicious domains. The domains are now unreachable, but we have a key log file from earlier triage. Can you figure out what happened and find the flag?

Artifacts: capture.pcapng, vcheck.7z, vcheck.log.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20056` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
