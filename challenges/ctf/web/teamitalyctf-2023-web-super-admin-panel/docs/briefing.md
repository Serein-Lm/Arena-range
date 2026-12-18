# Super Admin Panel (`teamitalyctf-2023-web-super-admin-panel`)

## 基础介绍
- **类别**：`web` | **难度段位**：`未定段`
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Try to hack our new and improved super admin panel!
There is a special surprise for you available at 127.0.0.1:1337!

Site: [http://superadminpanel.challs.teamitaly.eu](http://superadminpanel.challs.teamitaly.eu)

Author: @shishcat

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20143` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
