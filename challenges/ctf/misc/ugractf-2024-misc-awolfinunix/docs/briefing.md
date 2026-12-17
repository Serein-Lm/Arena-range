# 🚀 Blazingly fast 🚀 (`ugractf-2024-misc-awolfinunix`)

## 基础介绍
- **类别**：`misc` | **难度段位**：`青铜`（难度权重 `0.8`，基础分 `100`，加权满分 `80.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

They say Rust is a memory-safe language, which means that code that avoids unsafe can’t perform an insecure operation. This seems to indicate forbidding unsafe turns Rust into a safe sandbox, doesn’t it?

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20101` → `target:1337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
