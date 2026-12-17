# SimpleSmart (`bhackarictf-2026-pwn-simplesmart`)

## 基础介绍
- **类别**：`pwn` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

A junior intern at a legacy systems team wrote a tiny custom reference-counting library in C as a quick demo. Audit the demo and see what breaks.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20020` → `target:1337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
