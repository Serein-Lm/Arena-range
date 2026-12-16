# ASI 仿真平台拓扑构建、实战排障与本地 Arena 靶场体系借鉴指南

> 本目录随 9 套 ASI 导出靶场一并收口于本地 `Arena-range` 仓库的 [`docs/asi-platform-playbook/`](./)，沉淀我们在 **ASI 企业级仿真平台** 上构建 **9 套行业旗舰企业仿真世界（142 台业务 Host VM / 149 个平台拓扑节点、11–36 个声明安全域 / 6–24 个活跃安全域、2–14 台防火墙、409 条源业务连通边、539 条 DNS 清单记录、884 个服务端业务 API [总索引 1,097 条路由]、317 张数据表）** 的拓扑工程方法、12 类实战排障经验，以及将其全部导出为本地 **`arena-ecs-compose/1`（`range-bundle/2`）** 并同步接入 **`Arena Unified`** 的映射规范与平台借鉴路线图。

## 目录导航

| 文档 | 核心主题 | 适用读者 |
| --- | --- | --- |
| [`01-topology-construction-guide.md`](./01-topology-construction-guide.md) | **如何借助 ASI 平台构建企业级网络拓扑**：从零新建与分叉演进流程、四层声明式卡片模型、多防火墙纵深隔离、独立权威 DNS、组件重装流 vs 步骤追加流、三道闭环验收 | 靶场架构师、拓扑构建工程师 |
| [`02-pitfalls-and-troubleshooting.md`](./02-pitfalls-and-troubleshooting.md) | **实战踩坑与排障全记录**：12 类实战高危陷阱（精确报错/现象、根因分析、已验证解法与上线前检查清单） | 一线靶场开发者、自动化验证维护者 |
| [`03-lessons-for-local-arena-platform.md`](./03-lessons-for-local-arena-platform.md) | **ASI 平台对本地靶场体系的架构借鉴**：ASI vs `Arena Unified` / `arena-range` / `rgraph-go` 十维对比、8 大可吸收核心设计、P0/P1/P2 本地改造清单 | 平台架构师、Arena / rgraph-go 核心研发 |
| [`04-asi-to-arena-range-mapping.md`](./04-asi-to-arena-range-mapping.md) | **9 套 ASI 世界导出至本地 `arena-range` 的映射规范、静态资产与保真边界**：导出台账、端口规划、零未声明入口直连的网桥合成算法、各题 `static/` 目录说明与 VM-容器边界披露 | 靶场交付运维、赛事出题与评测负责人 |

## 快速检索关键字（Grep 友好）

- 拓扑声明与命令：`world create`、`desc check`、`desc push`、`desc precheck`、`plan --reinstall`、`apply --confirm`、`session exec --ro`、`world.yaml`、`kb/networks/`、`kb/patterns/`、`kb/components/`、`derive_flows`、`attack_boundary`
- 排障关键特征：`Illegal option -o pipefail`、`128 KB`、`409`、`behind`、`.Hosts`、`AUTO_INSTALL=true`、`8000` 字节截断、`prepare_failed`
- 本地接入与借鉴：`arena-ecs-compose/1`、`range-bundle/2`、`lifecycle_stage: iterating`、`arenactl ranges-sync`、`arena_builder validate`、`internal: true`、`Windows/AD`

## 仓库内关联交付物

- **9 套导出靶场（每套均内含完整 `deploy/`、`docs/`、`images/` 与 `static/` 静态架构/数据/拓扑资产）**：[`../../challenges/`](../../challenges/) 下的 `asi-changxing`、`asi-chengheng`、`asi-haisheng`、`asi-qichuan`、`asi-shanque`、`asi-xingchi`、`asi-xinglan`、`asi-xingyue`、`asi-yunqing`
- **目录索引与题组**：[`../../catalog.json`](../../catalog.json)（共 72 套）、[`../../groups/groups.yaml`](../../groups/groups.yaml)（新增 `asi-flagship-worlds` 题组）
- **仓库根说明**：[`../../README.md`](../../README.md)
