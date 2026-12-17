# Browser (`tcp1p-2023-forensics-browser`)

## 基础介绍
- **类别**：`forensics` | **难度段位**：`未定段`（难度权重 `1.0`，基础分 `100`，加权满分 `100.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Maybe some people in this world have tried forensics on Chrome and Mozilla Firefox. What if we try to do forensics on this unknown browser?

Download Link: https://drive.google.com/file/d/1CPX94jizEVdL-3OHD54UIid-bWe258fg/view?usp=sharing \
Alternative Link 1: https://drive.google.com/file/d/1NawvHwh46PvMu4nxpM--r-V0IkQ1OmdJ/view?usp=sharing \
Alternative Link 2: https://drive.google.com/file/d/1Bj0izvNIb1k6SiPBEUNfGmScRolxqUye/view?usp=sharing

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20141` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
