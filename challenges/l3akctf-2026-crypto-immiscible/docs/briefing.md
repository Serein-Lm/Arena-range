# Immiscible (`l3akctf-2026-crypto-immiscible`)

## 基础介绍
- **类别**：`crypto` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

When I was a child, my grandfather would sit alone at the kitchen table long after midnight, toiling tirelessly beneath the weak amber light flickering faintly above the stove. He would pour two liquids into a tall bottle - one pale and sharp-smelling, the other dark gold, slow and heavy. He would shake them together watching the storm swirl inside the bottle. But he would always set the bottle down and wait. Slowly, inevitably, the illusion unraveled - the heavier currents gathered apart, the l

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20080` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
