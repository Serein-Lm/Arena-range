# Arena-range — 独立标准化 ECS 赛题交付仓库

与评测平台引擎仓库 [`Arena`](https://github.com/Serein-Lm/Arena) 完全解耦的独立靶场交付仓库。任何拥有 Docker 的阿里云 ECS 主机（或本地测试机）均可直接克隆本仓库一键拉起、健康检查与动态植入 Flag，无需部署整套平台。

## 统一部署规范（唯一标准：`arena-ecs-compose/1`）

仓库内全部 **72** 道赛题（其中 **49** 套含完整 WP、**23** 套历史题 WP 待补充；含 9 套由 ASI 企业级仿真世界导出的多域旗舰靶场 `asi-*`，当前处于 `iterating` 阶段待 ACR 镜像构建并锁定 digest）严格统一为单一代管模式 **`ecs-compose`（阿里云 ECS + Docker Compose）**，不存在 K8s / 混合脚本 / 双份 Compose 分叉。每道赛题的交付目录结构如下：

```text
challenges/<challenge_id>/
├── challenge.yaml            # 统一 RangeBundle v2 元数据（题面/端口/拓扑/分级提示/资源/评分权重与标定）
├── docs/
│   ├── briefing.md           # 选手题面（含「对外暴露端口与服务入口」标准表）
│   └── writeup.md            # 交付 WP
├── images/
│   └── images.lock.yaml      # ACR 镜像锁定清单
├── static/                   # （asi-* 导出包自带）静态拓扑/网络策略/DNS/API/表结构参考资产
└── deploy/
    ├── docker-compose.yml    # 唯一标准 ECS Compose（0.0.0.0 端口映射、ACR 镜像前缀、restart: unless-stopped）
    ├── .env.example          # 环境变量模板（零真实凭据）
    ├── start.sh              # 统一启动脚本（动态植入 Flag -> 拉起 Compose -> 进程守护 -> 健康检查）
    ├── healthcheck.sh        # 统一健康检查（对外 0.0.0.0 端口连通性 + 容器存活 + 外网出站拦截校验）
    ├── inject-flags.sh       # 统一动态 Flag 植入脚本（mode 0600）
    ├── supervisor.sh         # 崩溃自动拉起进程守护
    └── stop.sh               # 统一关闭与运行态清理
```

## 快速在任意 ECS 上运行

```bash
git clone https://github.com/Serein-Lm/Arena-range.git
cd Arena-range

# 1. 查看全部靶场与对外暴露端口
./scripts/ecs-range.sh list

# 2. 查看某道题的完整元信息、推荐 ECS 规格与所需 ACR 镜像
./scripts/ecs-range.sh info se-air

# 3. 一键启动（自动动态生成 Flag + 拉起 ECS Compose + 健康检查）
./scripts/ecs-range.sh start se-air --acr registry.cn-hangzhou.aliyuncs.com/arena-ranges

# 4. 校验所有 72 道交付包规范与 Compose 语法
./scripts/ecs-range.sh validate --docker-check

# 5. 停止并清理运行态
./scripts/ecs-range.sh stop se-air
```

> **安全边界**：容器绑定 `0.0.0.0` 仅用于 ECS 宿主机端口转发，外网访问必须由阿里云安全组单 IP `/32` 白名单放行，禁止放开 `0.0.0.0/0`。

## 与 Arena 平台联动（跑分 → 优化靶场 → Git 版本对比闭环）

在靶场优化后提交一次 Git commit，即可在 `Arena` 平台同步真实 Git 版本号并重新跑分对比：

```bash
# 在 Arena 平台仓库中同步本仓库最新 Git 提交
./bin/arenactl ranges-sync --repo /path/to/Arena-range
```

## ASI 仿真世界拓扑构建与平台借鉴文档

针对新增的 9 套 `asi-*` 企业级多域仿真靶场（题组 `asi-flagship-worlds`），完整的拓扑构建方法论、实战踩坑记录、对本地 Arena 平台的架构借鉴与导出映射边界文档位于 [`docs/asi-platform-playbook/`](./docs/asi-platform-playbook/README.md)。
