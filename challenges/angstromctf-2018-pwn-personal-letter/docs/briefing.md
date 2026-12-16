# Personal Letter (`angstromctf-2018-pwn-personal-letter`)

## 基础介绍
- **类别**：`pwn` | **难度段位**：`青铜`（难度权重 `0.8`，基础分 `100`，加权满分 `80.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

个人信件程序：输入名字，生成一封信。注意存在 printCard 中的堆溢出与 printFlag 函数（fopen("flag.txt")）。

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20005` → `target:1337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
