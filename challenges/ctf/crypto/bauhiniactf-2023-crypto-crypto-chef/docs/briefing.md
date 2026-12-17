# Crypto Chef (`bauhiniactf-2023-crypto-crypto-chef`)

## 基础介绍
- **类别**：`crypto` | **难度段位**：`青铜`（难度权重 `0.8`，基础分 `100`，加权满分 `80.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Some wild seasoning and ingredients appeared! What can be done with them?

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20015` → `target:9999`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
