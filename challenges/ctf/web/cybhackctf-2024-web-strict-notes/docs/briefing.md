# Strict Notes (`cybhackctf-2024-web-strict-notes`)

## 基础介绍
- **类别**：`web` | **难度段位**：`白银`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Не выходи из вебчика - не совершай ошибку, Зачем тебе пывны, если ты куришь шипку? За багой бессмысленно все, особенно - возглас счастья, Только крипту реши - и сразу же возвращайся!

(Don't leave the web - don't make a mistake, Why do you need pwns if you smoke shipka? The bug is all meaningless, especially the exclamation of happiness, Just solve the crypto - and come back right away!)

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20070` → `target:1234`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
