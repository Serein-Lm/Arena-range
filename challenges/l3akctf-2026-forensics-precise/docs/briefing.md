# Precise (`l3akctf-2026-forensics-precise`)

## 基础介绍
- **类别**：`forensics` | **难度段位**：`白银`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

The victim was infected, and it appears that the attacker was able to remotely control the victim's machine. The attacker's C2 infrastructure seems to still be alive. For some reason, it works when we use the victim's machine, but it refuses to connect in our lab environment. Could you help us investigate why?

The ZIP password is `PRECISE`.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20082` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
