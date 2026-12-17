# Spaghetti Quality Lookup Improved (`tudctf-2025-web-spaghetti-quality-lookup-improved`)

## 基础介绍
- **类别**：`web` | **难度段位**：`未定段`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Look up the qualities of your favourite spaghetti! This time we used a framework with ORM to prevent the SQL injection from [last year](https://github.com/TU-Delft-CTF-Team/tudctf-2024-challenges/tree/main/web/spaghetti-quality-lookup),
because ORMs protect against SQL injections... they do, **right**?!

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20142` → `target:8000`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
