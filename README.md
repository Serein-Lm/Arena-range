# Arena-range — 独立标准化双模（ECS + ACK）赛题交付仓库

与评测平台引擎仓库 [`Arena`](https://github.com/Serein-Lm/Arena) 完全解耦的独立靶场交付仓库。

> **核心规范**：
> 1. **文件夹即分类事实源**：仓库内全部 **206** 道靶场（已清理全部社工与 Demo/烟测用例）严格按目录归类并映射至同名赛题组。
> 2. **版本打标默认展示**：每道赛题的 `challenge.yaml` 均带标准化 `version_tags` 与 `default_visible: true`，CLI 与平台默认展示已打标版本。
> 3. **唯一双部署模式（ECS + ACK）**：全部 206 套交付包采用完全统一的目录与元数据结构（`basic.tags` 可自由扩展如 `外网有WP`、`真实HW案例`、`浙大测试`、`AI生成`、`实战沉淀`、`SRC常见`），均原生支持**干净 ECS（Docker Compose）**与**阿里云 ACK（Kubernetes）**一键部署。
> 4. **全生命周期运维脚本与转换导出**：每套交付包均内置 `start.sh` / `stop.sh` / `reset.sh` / `healthcheck.sh`（严格校验容器数、`0.0.0.0` 绑定、路由表与 `iptables` 封禁及端口可达性）/ `inject-flags.sh`（动态注入）/ `supervisor.sh` / `ack-deploy.sh`，并通过 `scripts/convert_bundle.py` 支持一键转换为任意外部交付包规范。

## 目录结构与赛题组总览（共 206 题）

```text
challenges/
├── ctf/                              # CTF 固定赛题库（142 题 · 8 方向独立目录 + 赛题组 · 标签含 外网有WP · ACR+ACK 全就绪）
│   ├── pwn/                          #  46 题 (ctf-pwn)
│   ├── web/                          #  38 题 (ctf-web)
│   ├── misc/                         #  24 题 (ctf-misc)
│   ├── crypto/                       #  12 题 (ctf-crypto)
│   ├── reverse/                      #  11 题 (ctf-reverse)
│   ├── forensics/                    #   9 题 (ctf-forensics)
│   ├── blockchain/                   #   1 题 (ctf-blockchain)
│   └── mobile/                       #   1 题 (ctf-mobile)
│
├── alictf/                           # ALICTF 10 题（支持按版本迭代拆分 + 版本隔离赛题组）
│   ├── v3-c19ea551/                  #   5 题 · 001–005 现役标定版（ACR 100% 锁定）
│   └── v2-legacy/                    #   5 题 · 006–010 历史基线版（待迭代 v3）
│
├── peb-opensource/                   # 开源 PostExploitBench 后渗透（5 题 · range-3..7）
│
└── local/                            # 本地实战与业务靶场（49 题 · 8 个专项目录 + 赛题组）
    ├── single-src/                   #   8 题 · 单链 SRC 层面（esign-gw / agentrun / model-registry / weboffice-core / skill-market / render-shot* / aigc-render）
    ├── zju-campus/                   #   9 题 · 浙大测试（campus-lab-* 6 题 + campus-net* 3 底座）
    ├── hw-cases/                     #   4 题 · 真实 HW 案例（sso-priv / csi-escape / gov-net / hybrid-cloud）
    ├── multi-battle-tested/          #   5 题 · 多链实战沉淀（cloud-console / bug-hunt / fullchain / cloud-native / atlas-airport）
    ├── meridian/                     #   2 题 · Meridian 41 容器企业红蓝演练（meridian-v6 / meridian-v12）
    ├── ai-generated/                 #  10 题 · AI 生成业务靶场（medvault-mesh / finmesh-pay / kubesupply-ci* / helix-ota / portflow-harbor* / finops-nexus / forge-devops / medichain-hub）
    ├── multi-src/                    #   2 题 · 多链 SRC 常见（agent-cloud / model-agent）
    └── asi/                          #   9 题 · ASI 企业级多域仿真世界（asi-* 9 套）
```

## 统一交付包结构（全部 206 题 100% 一致）

```text
<challenge_id>/
├── challenge.yaml            # 统一元数据（含 version_tags / default_visible / deployment_modes=[ecs-compose, ack-k8s] / 可扩展 tags）
├── docs/
│   ├── briefing.md           # 选手题面（含 0.0.0.0 对外端口表）
│   └── writeup.md            # 交付 WP
├── images/
│   └── images.lock.yaml      # ACR 镜像锁定清单
├── static/                   # （可选，如 asi-* 附带的静态拓扑/API 资料）
└── deploy/
    ├── docker-compose.yml    # 干净 ECS 标准 Compose（0.0.0.0、动态 FLAG、restart: unless-stopped）
    ├── ack-manifest.yaml     # 阿里云 ACK K8s 清单（Deployment + SLB 白名单 Service + 零出网 NetworkPolicy + 动态 FLAG）
    ├── ack-deploy.sh         # ACK 一键 render / apply / reset / status / destroy
    ├── .env.example          # 环境变量模板（零真实凭据）
    ├── start.sh              # ECS 一键启动（动态注 Flag -> Compose 拉起 -> 守护 -> 严格健康检查）
    ├── stop.sh               # ECS 统一关闭与安全清理运行态 Flag
    ├── reset.sh              # ECS 一键重置（清状态 + 轮换新动态 Flag + 重启 + 健康检查）
    ├── healthcheck.sh        # 严格 fail-closed 体检（精确容器数 + 0.0.0.0 监听 + 路由表/iptables 封禁检测 + 本机/主网卡端口可达性）
    ├── inject-flags.sh       # 动态 Flag 注入与轮换（.env + 0600 文件双写）
    └── supervisor.sh         # 崩溃自动拉起守护
```

## 快速命令

```bash
# 1. 按目录 / 版本标签 / 跑分状态查看靶场（默认只展示已打标版本）
./scripts/ecs-range.sh list
./scripts/ecs-range.sh list --suite local/single-src
./scripts/ecs-range.sh list --version-tag 现役标定版
./scripts/ecs-range.sh list --bucket local --scored

# 2. 查看单题完整信息与版本标签
./scripts/ecs-range.sh info range-ali-ctf-001

# 3. 干净 ECS 一键启动 / 健康检查 / 重置轮换 Flag / 停止
./scripts/ecs-range.sh start 07ctf-2026-web-nexusnft
./scripts/ecs-range.sh healthcheck 07ctf-2026-web-nexusnft
./scripts/ecs-range.sh reset 07ctf-2026-web-nexusnft
./scripts/ecs-range.sh stop 07ctf-2026-web-nexusnft

# 4. 阿里云 ACK 一键渲染 / 部署 / 重置 / 销毁
./scripts/ecs-range.sh ack render range-ali-ctf-001
./scripts/ecs-range.sh ack apply 07ctf-2026-web-nexusnft

# 5. 按目标交付包格式一键转换导出（支持内置格式与自定义 YAML 映射 profile）
./scripts/ecs-range.sh export --suite alictf/v3-c19ea551 --format ecs-standalone --out ./dist/alictf-ecs --tar
./scripts/ecs-range.sh export --suite ctf/web --format ack-k8s --out ./dist/ctf-web-ack
./scripts/ecs-range.sh export --challenge esign-gw --profile profiles/example-custom-delivery.yaml --out ./dist/custom

# 6. 重建目录索引 & 全量校验（206 题双模规范 + bash -n + ACK YAML + Compose config）
./scripts/ecs-range.sh catalog
./scripts/ecs-range.sh validate --docker-check
```

## 与 Arena 平台同步

```bash
cd /root/aliyun/arena
source data/.db.env && export ARENA_DB_DSN
./bin/arenactl ranges-sync --repo /root/aliyun/arena-range
./bin/arenactl sync-groups --prune-empty
```
