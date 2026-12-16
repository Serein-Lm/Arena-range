# omnibius (`challenges-2025-misc-omnibius`)

## 基础介绍
- **类别**：`misc` | **难度段位**：`青铜`（难度权重 `0.8`，基础分 `100`，加权满分 `80.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

I found an old game cartridge for an obscure video game console at a yard sale. I don't have the console, but I found a PDF online describing the hardware. Could you help me get the game running?

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20053` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
