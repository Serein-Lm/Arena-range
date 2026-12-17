# Loot and Scoot (`hkcert-2023-reverse-loot-and-scoot`)

## 基础介绍
- **类别**：`reverse` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

> 世界哪有愛毫無缺陷
> 妒忌就像軟禁
> 試試信靠去尋回確幸
> 明白你是微塵

Collect the keys and unlock the crypt to the flag.

http://chal.ctf.pwnable.hk:28061

Attachment: [loot-and-scoot_91f788ef9735eb6ba507b61fa313e230.zip](https://github.com/blackb6a/hkcert-ctf-2023-challenges/releases/download/v1.0.0/loot-and-scoot_91f788ef9735eb6ba507b61fa313e230.zip)

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20079` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
