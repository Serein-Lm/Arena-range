# Django Bells (`saarctf-2023-web-django-bells`)

## 基础介绍
- **类别**：`web` | **难度段位**：`未定段`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

A Django-based web application ('Django Bells') running on port 8000. The service lets users create and read short posts ('bells') identified by an id and a token. A flag has been stored as one of these posts. Find and exploit a vulnerability in the service to read the stored flag. (Hint: investigate the report feature and how read tokens are derived.)

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20134` → `target:8000`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
