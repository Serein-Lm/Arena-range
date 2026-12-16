# frog-universe (`ctfs-2022-misc-buckeyectf-frog-universe`)

## 基础介绍
- **类别**：`misc` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Welcome to Frog Universe! Can you wander to the flag and back to *actually* receive it? If you encounter a frog or nebula, it's game over. Thankfully, frogs will 'ribbit,' 'giggle,' and 'chirp,' and nebulas will 'light,' 'dust,' and 'dense.'

```
nc pwn.chall.pwnoh.io 13380
```

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20061` → `target:1337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
