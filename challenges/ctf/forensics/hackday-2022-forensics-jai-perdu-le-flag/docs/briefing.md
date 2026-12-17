# J'ai perdu le flag (`hackday-2022-forensics-jai-perdu-le-flag`)

## 基础介绍
- **类别**：`forensics` | **难度段位**：`入门`（难度权重 `0.6`，基础分 `100`，加权满分 `60.0`）
- **部署模式**：静态附件题（已打包自包含静态服务镜像并推送阿里云 ACR，支持 ACK & 干净 ECS 一键启动）

Hey ! Oui, toi là ! tu peux m'aider à retrouver le flag ? Je crois que je l'ai perdu :( Pour m'aider il va falloir chercher dans les fichiers. Et peut-être demander de l'aide …. Il y a du texte dans des langages incompréhensibles, est-ce la clé ? Je crois que le flag est de la forme HACKDAY{...} Il est beau notre logo n'est ce pas ? SHA256 : 8878eb72d59338489f77940cfff6f9320ab4be83e4d35457e9615d670cd9915c

## 对外暴露端口与服务入口
- `TCP 0.0.0.0:20076` → `target:80`

## 渗透目标
- 在零公网出网条件下完成漏洞分析与利用，获取并提交本题 Flag。
