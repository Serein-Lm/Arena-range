# spoink (`uiuctf-2022-web-spoink`)

## 基础介绍
- **类别**：`web` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

forget PHP, Java is the new best thing

instancer: https://spoink.chal.uiuc.tf

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20103` → `target:8080`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
