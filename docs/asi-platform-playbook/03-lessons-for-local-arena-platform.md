# 03 · ASI 平台对本地靶场体系（Arena Unified / arena-range / rgraph-go）的架构借鉴

本文结合本地三套仓库的真实工程现状——**`Arena-range`**（独立标准化 ECS 靶场仓库）、**`Arena Unified`**（评测调度平台与 Go/Python 校验构建链）与 **`rgraph-go`**（关系图与靶场元数据引擎）——系统对比 ASI 平台的工程强项，提出 8 大可落地架构借鉴与 P0/P1/P2 改造蓝图。

---

## 1. ASI 与本地靶场体系十维全景对比

| 维度 | ASI 平台能力特征 | 本地 Arena Unified + arena-range 现状 | 差距分析与互补机会 |
| --- | --- | --- | --- |
| **底层运行时** | 完整 QEMU/KVM 虚拟机 + 独立路由器/防火墙 VM（L3 有状态 `nftables`）+ 原生支持 Linux 与 Windows/AD 混跑 | 单一统一标准 `arena-ecs-compose/1`（ECS + Docker Compose Linux 容器） | 本地启动快、成本低、交付一致；但缺乏 L3 有状态防火墙、内核网络隔离与原生 Windows/AD 能力 |
| **拓扑单一事实源** | 声明式 `zones / devices / policy / connects` 一份声明驱动路由器、防火墙与子网落地 | `deploy/docker-compose.yml` 网桥与 `challenge.yaml` `basic.topology` 需分别维护，易发生漂移 | **P1 核心借鉴**：引入声明式拓扑 IR，同源编译出 Compose 网络与 `basic.topology` |
| **启动前连通性证明** | 内置 `version topology` 与 `version reach <src> <dst> [--port]` 静态可达性求解器 | `scripts/validate.py` 与 `arena_builder` 校验语法/Schema/密钥，但**不验 Compose 网络是否存在 DMZ 越权直连** | **P0 立即吸收**：在本地校验链加入静态 Compose 邻接图隔离证明器 |
| **真实度与防泄密门禁** | `desc precheck`（静态）+ `world issues`（运行期）自动审查“是否露出造景痕迹” | `pkg/contracts` 与 `arena_builder` 已有优秀的云密钥、明文 Flag 与 `operatorText` 扫描，缺真实度审查 | **P0 立即吸收**：叠加真实度 Linter（自曝命名/假数据/真实地名检查） |
| **只读设备与运行态内省** | `session exec <dev> --ro nft|routes|dnsmasq|conntrack` 提供受控只读网络取证视角 | `healthcheck.sh` 侧重存活、入口端口与出站阻断；历史脚本甚至存在单容器存活与命令缺失误报风险（已在 `asi-*` 修复为 fail-closed） | **P0/P1 吸收**：推广 fail-closed 健康检查，并增设只读网络隔离自检命令 |
| **不可变版本与变更预演** | `r-*`（修订）-> `op-*`（改动清单/`requires_confirm`）-> `*.uN`（不可变快照），支持 `session to-card` | `arena` 已实现 `BundleHash`、`challenge_versions` 与 `arenactl ranges-sync` Git 历史追踪 | 保持 Git 驱动优势，可补充变更影响面 diff 与隔离破坏预警 |
| **世界与赛题解耦** | **企业世界（World）** 与 **题目/攻击卡（Task）** / **封卷（Paper）** 彻底分离，同一企业世界可派生多道独立赛题 | 当前 `arena-range` 中 1 个挑战目录基本绑定 1 套固定 Flag 与 1 份题面 | **战略借鉴**：探索「共享企业底座 + 轻量漏洞/Flag Overlay」复用模式，显著降低重型企业靶场边际研发成本 |
| **动态 Flag 与标定评分** | 偏重环境侧状态核验、故障注入与验题流水线（`review start`） | `Arena Unified` 在单 IP `/32` 白名单、动态 Flag 注入、多维标定评分（完成度/成本/耗时/Hint 扣分）与 Portal 零泄露投影上非常成熟 | 保持本地 Arena 在评测公平性、标定模型与选手零泄露投影上的领先优势 |
| **自动化黑盒验收** | 平台提供运行现场，但需建设方自建反通胀黑盒验收套件 | 缺少开箱即用的 Playwright + 多源隔离矩阵 + API 实值联动发版前 CI 门禁 | **P1 吸收**：把本轮与 `codx` 沉淀的零通胀校验规则纳入 `arena-range` 验收流水线 |
| **Windows / AD 生态** | `SKILL.md` 明确支持 Linux 与 Windows/AD 域控、PowerShell/GPO/入域场景混跑 | 当前全部 72 套 `arena-range` 均为 Linux 容器，**0 套原生 Windows/AD 靶场** | **P2 演进**：在保留 `ecs-compose` 主栈的前提下规划混合 KVM+容器双栈底座 |

---

## 2. 最值得本地平台学习的 8 大核心工程设计

### 2.1 声明式拓扑 IR + 同源编译器（消除 Compose 与前端拓扑漂移）

**ASI 的启发**：网络区划、防火墙策略、角色绑定全部由同一份声明驱动，不存在「图上隔离了、实际网桥打通了」的割裂。

**本地落地方案**：
- 在 `rgraph-go` 或 `arena-range` 引入统一 `topology.spec.yaml`（`zones`、`services`、`connects`、`exposed_ports`、`dns_aliases`）；
- 单一编译器同时产出：
  1. `deploy/docker-compose.yml`（按本次 9 套 `asi-*` 验证过的四层隔离合成算法，保证 `<= 28` 网桥、0 缺失边、0 未声明入口直连）；
  2. `challenge.yaml` 的 `basic.topology`（包含严格符合 `challenge.v2.schema.json` 枚举的 `role` 与带 `port` 的 `edges`）；
  3. 供运行期验收使用的「预期阻断矩阵」清单。

### 2.2 启动前静态 Compose 隔离图证明器（对标 `version reach`）

**ASI 的启发**：在真正花几分钟启动环境之前，用静态图论求解器先证明策略可达性与隔离性。

**本地落地方案**：
- 在 `arena-range/scripts/validate.py`、`arena/builder` 与 `arena/pkg/challengebuild/builder.go` 中新增静态 Compose 图审计：
  1. 核验所有非入口网桥均显式设置 `internal: true`；
  2. 核验单个 Compose 网桥总数 `<= 28`，防止在标准 Docker Engine 默认约 30 个内置 IPv4 地址池上启动失败；
  3. 核验 `basic.topology.edges` 每条声明边在 Compose 中至少共享 1 张网络；
  4. 核验所有未在 `edges` 声明的「入口容器 (`entry: true`) <-> 内网容器」之间共享网桥数为 **0**，并要求任何直连 `database`/`crown` 的入口边必须显式声明并经过审查。

### 2.3 统一三套校验口径 + 叠加真实度 Linter（对标 `desc precheck` / `world issues`）

本次 `codx` 独立复核暴露出一个极有价值的本地工程问题：本地同时存在 `arena-range/scripts/validate.py`、`arena/schemas/challenge.v2.schema.json`、`arena/builder (arena_builder)` 与 Go `pkg/challengebuild` 四处校验，且规则未完全统一（例如 `role: infra` 与 `basic.writeup_file` 被 JSON Schema 和 `arena_builder` 拦截，却被 `validate.py` 放行）。

**本地落地方案**：
- 让 `arena-range/scripts/validate.py` 与 `arena` CI 统一对齐 `challenge.v2.schema.json` 与 `arena_builder` 规则；
- 在现有零密钥与零 `operatorText` 扫描之上，针对企业仿真类靶场增加真实度 Linter（检测自曝命名 `mock`/`stub`/`seeded`、真实地名/真实品牌词、非业务 `/health` 充数等）。

### 2.4 Fail-Closed 健康检查与只读运行态内省（对标 `--ro nft|routes`）

**本次已率先在 9 套 `asi-*` 落地的改进**（建议推广至全库其余 63 套靶场）：
- 废弃 `ps --status running --quiet | grep -q .`（只要 1 个容器活着就误报成功），改为**校验运行容器数达到服务总数**（`RUNNING_COUNT == EXPECTED_SERVICES`，且在 `supervisor.sh` 中对 `docker compose ps` 异常容错避免守护进程提前退出）；
- 废弃「容器 `exec` 失败或缺少 `curl`/`wget` 时静默判出站阻断成功」的弱检查，改为通过 `stdin` 传递探针脚本的 **fail-closed 校验**（精确区分 `42`=出站泄露、`43`=缺少探针、`44`/非零=执行或语法异常、仅真实网络不可达/超时错误码判 `0`=已阻断，遍历**全部**对外暴露容器，并在 `start.sh` 体检失败时自动执行 `stop.sh` 回滚）；
- 后续在 `scripts/ecs-range.sh` 中增加 `inspect-net <cid>` 只读子命令，利用 `docker network inspect` 输出各网桥 `Internal` 状态与成员列表供审计留痕。

### 2.5 底座世界与赛题/漏洞 Overlay 解耦

像 `asi-xinglan`（26 服务）、`asi-yunqing`（25 服务）、`asi-qichuan`（25 服务）这样的企业级底座开发与镜像构建成本较高。借鉴 ASI「World + Attack/Fault Card」分离思想，可在本地规划：
- 同一套企业底座镜像与基础网络拓扑作为共享基础层；
- 多道赛题通过轻量级 Overlay Compose（挂载不同漏洞配置、不同 `inject-flags.sh` 阶段落点与不同题面）从同一底座派生，既大幅复用构建与存储成本，又能产出覆盖不同技术方向的系列赛题。

### 2.6 按阶段单文件最小权限 Flag 挂载与动态内部凭据

- **最小权限 Flag 挂载**（已在 9 套 `asi-*` 落地）：每枚动态 Flag 写入独立 `flagN.txt`（`0600`）并仅只读挂载到其所属的 `target_service` 容器，彻底杜绝攻破入口容器顺手读走全部深层 Flag；同时 `start.sh` 统一将 `ARENA_FLAG_DIR` 规范化为绝对路径并写入 `.runtime-flags.env`，`stop.sh` 按记录路径安全清理；
- **动态内部凭据（对标 `@@SECRET@@`）**：在 `inject-flags.sh` 之外引入可选的 `inject-secrets.sh`，每次开赛动态生成数据库密码、会话密钥与内部签名盐值。

### 2.7 选手视角零剧透与反通胀验收闭环

- **选手视图脱敏**：`codx` 复核特别指出，`Arena` 的选手投影默认下发 `basic.topology` 的节点、角色与边，如果题面同时追求“纯黑盒未知内网发现”，平台侧应为多链企业题提供 `topology_visibility: entry_only | zones_only | full` 开关，防止选手直接从前端拓扑图看穿内网全貌；
- **零通胀自动化验收门禁**：把 Playwright 0 Console/Page Error 检查、探针 `exit_code == 0` 的多源隔离验证、剔除 `/health*` 后的 `json.loads()` 实值业务联动验证沉淀为 `arena-range` 新题入库前的标准 CI。

### 2.8 混合双栈演进：补齐 Windows / Active Directory 能力缺口

ASI 具备原生 Windows/AD 域控与 GPO/PowerShell 编排能力，而本地 `arena-range` 当前全部 72 套靶场均为 Linux 容器。建议保持 `arena-ecs-compose/1` 作为 Linux 靶场黄金标准不变，在 `Arena Unified` 的 `pkg/contracts` 与 `pkg/runner` 中规划第二代可选运行时 `ecs-hybrid-kvm/1`（单台支持嵌套虚拟化的 ECS 上混跑 Docker Compose + QEMU/KVM Windows 域控 VM，复用现有的单 IP `/32` 白名单与动态 Flag 协议）。

---

## 3. 本地三仓库 P0 / P1 / P2 可落地改造清单

| 优先级 | 目标仓库 / 模块 | 具体改造项 | 核心收益 |
| --- | --- | --- | --- |
| **P0** | `arena-range/scripts/validate.py` | 对齐 `arena/schemas/challenge.v2.schema.json` 与 `arena_builder` 规则，并加入 **静态 Compose 隔离图检查**（`internal: true`、`<= 28` 网桥、零未声明入口直连） | 统一四端校验口径，毫秒级拦截 Schema 与隔离缺陷 |
| **P0** | `arena-range/challenges/*/deploy/` | 将本次 `asi-*` 已验证的 **fail-closed `healthcheck.sh` / `supervisor.sh`**、**绝对路径 `ARENA_FLAG_DIR`** 与 **按阶段单文件 Flag 挂载** 推广至原有 63 套靶场，并消解既有 `18660` / `18980` 端口重复 | 彻底消除健康检查假阳性与 DMZ 越权读 Flag 风险 |
| **P1** | `arena/pkg/contracts` & Portal API | 新增 `basic.topology_visibility`（`entry_only` / `zones_only` / `full`）投影策略，兼顾前端可视化与真黑盒内网探索 | 避免多链靶场内网拓扑向选手提前剧透 |
| **P1** | `rgraph-go` + `arena-range/scripts/` | 落地 **声明式拓扑 IR -> Compose + `basic.topology` 同源编译器** 与 `ecs-range.sh inspect-net` 只读隔离自检 | 消除拓扑元数据与 Compose 漂移，补齐运行态审计 |
| **P1** | `arena` + `arena-range` | 支持 **`base_world` + `overlay`** 企业底座复用机制，配套零通胀黑盒验收脚本（Playwright + 隔离矩阵 + 真实度 Linter） | 显著降低大型企业靶场的重复构建成本与验收人工投入 |
| **P2** | `arena/pkg/runner` | 设计并验证 **`ecs-hybrid-kvm/1`** 混合双栈运行时 | 补齐本地靶场在 Windows / Active Directory 域攻防领域的空白 |
