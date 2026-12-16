# leakynote v3 (`teamitalyctf-2023-web-leakynote-v3`)

## 基础介绍
- **类别**：`web` | **难度段位**：`未定段`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

After @strellic leakynote and leaklessnote, I decided to make my own note service.

I'm sure it's secure.
Can you prove me wrong?

Site: [http://leakynote.challs.teamitaly.eu](http://leakynote.challs.teamitaly.eu)

Flag format: `flag{[a-z0-9]+}`

Authors: @Alemmi, @Xato

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20120` → `target:1337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
