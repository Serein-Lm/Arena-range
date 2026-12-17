# easyheap (`hkcert-2021-pwn-easyheap`)

## 基础介绍
- **类别**：`pwn` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：动态靶标服务（支持 ENV `FLAG` 实时注入，已推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

```bash
nc chalp.hkcert21.pwnable.hk 28359
```
Think out of the box [here](https://www.youtube.com/watch?v=YhZdyYq9zRk&t=110s)

### Attachments

- [easyheap_bcb0822e7b6e4e92fab858506572a972.zip](https://github.com/blackb6a/hkcert-ctf-2021-challenges/releases/download/v1.0.0/easyheap_bcb0822e7b6e4e92

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20078` → `target:1337`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
