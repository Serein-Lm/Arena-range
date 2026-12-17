# Countersign (`haruulzangi-2026-misc-countersign`)

## 基础介绍
- **类别**：`misc` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Every civic kiosk logs one human signature and one counterpart
signature for every action. Compliance taps the wire to prove it:
whatever the human typed, and whatever the counterpart showed back.

>

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20077` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
