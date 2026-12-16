# PEG_CHEAT (`sunshinectf-2022-misc-peg-cheat`)

## 基础介绍
- **类别**：`misc` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

>Silicon Bridge is the classic thrilling game of chance! All you need to do is cross the bridge that's made up of two rows of silicon tiles. But be careful! At each step, one of the two silicon tiles will not support your weight! Can you make it to the end?

That's what the description on this game cartridge says, but Silicon Bridge seems impossible. Maybe there's some way to cheat?

`nc sunshinectf.games 22704`

Author: kcolley

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20094` → `target:22704`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
