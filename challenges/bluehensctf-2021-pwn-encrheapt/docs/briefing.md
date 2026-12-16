# EncrHeapt (`bluehensctf-2021-pwn-encrheapt`)

## 基础介绍
- **类别**：`pwn` | **难度段位**：`青铜`（难度权重 `0.8`，基础分 `100`，加权满分 `80.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

A custom encryption/decryption service with heap-based operations. The service offers encrypt/decrypt menu options and uses a key-based XOR scheme. Exploit the heap vulnerability to gain code execution and read the flag.

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20039` → `target:1337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
