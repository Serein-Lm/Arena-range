# Single Sign off (`nitectf-2025-web-single-sign-off`)

## 基础介绍
- **类别**：`web` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Our organization made a new Single Sign-On portal because we thought it would make everything easier. All our secrets are now locked away securely!

Web challenge: a Document Portal (libcurl 7.80.0, CVE-2025-0167), an SSO service (nite-sso), and a nite-vault. Exploit the .netrc credential leak via redirect + the CURLE_TOO_MANY_REDIRECTS handling flaw to access nite-vault and get the flag (env FLAG).

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20124` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
