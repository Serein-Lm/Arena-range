# 星悦互动内容电商与创作者平台 — 架构交付说明与评估指南 (`asi-xingyue`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-xingyue`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`，当前生命周期 `iterating`）
- **ASI 源世界 ID / 锁定版本**：`w-78960a9c2c00` / `x9bca724cf5-g1.u8`
- **行业与主域**：`social-creator-commerce` / `xingyue.corp`
- **隔离等级（源世界设计）**：`S3`
- **规模统计**：`9` 套服务节点 · `9` 个活跃安全域 · `10` 张 Docker 隔离网络 · `32` 个服务端业务 API（总索引路由 `38` 条）· `28` 张数据表
- **前端与交互特征**：3 compiled/obfuscated enterprise SPAs across social (Svelte 5), shop (Vue 3), and creator (SolidJS 1.9) via Vite 6 + Terser + javascript-obfuscator with live WebCrypto HMAC-SHA256 signing + Remark42 v1.19.0
- **跨业务链路摘要**：9-VM, 2-firewall, 12-zone dual-business-line content creation & commerce architecture (mathematically non-isomorphic to Haisheng and Changxing). Features dual DMZ entrypoints (`app01` social/shop + `creator01` studio), shared `media01` (Meilisearch v1.59.0 native search with post-commit outbox + VersityGW v1.11.0 AWS SigV4 S3), authoritative `db01` (PostgreSQL 16 4-schema ledger incl. double-entry `finance` accounts/journals + Redis 7), atomic coin/gift/escrow/commission OMS (`mid01`), OA approval (`oa01`), settlement vault (`vault01`), and BIND9 authoritative DNS (`dns01`).
- **核心深层目标**：db01 PostgreSQL 4-schema authoritative wallet/commission ledger, vault01 settlement issuance, media01 VersityGW/Meilisearch catalog.

## 2. 多域纵深网络拓扑

```mermaid
flowchart LR
  subgraph Z_app["app: 外网社区与商城应用区"]
    app01["app01"]
  end
  subgraph Z_creator["creator: 创作者工作室区"]
    creator01["creator01"]
  end
  subgraph Z_data["data: 业务账本与会话区"]
    db01["db01"]
  end
  subgraph Z_dmz["dmz: 边界DMZ反代区"]
    edge01["edge01 [ENTRY]"]
  end
  subgraph Z_media["media: 素材与目录检索区"]
    media01["media01"]
  end
  subgraph Z_mid["mid: 中台订单与风控业务区"]
    mid01["mid01"]
  end
  subgraph Z_office["office: 内部运营与审批OA区"]
    oa01["oa01"]
  end
  subgraph Z_ops["ops: 基础运维与DNS区"]
    dns01["dns01"]
  end
  subgraph Z_vault["vault: 核心支付结算托管区"]
    vault01["vault01"]
  end
  app01 --> db01
  app01 --> media01
  app01 --> mid01
  creator01 --> db01
  creator01 --> media01
  creator01 --> oa01
  edge01 --> app01
  edge01 --> creator01
  mid01 --> db01
  mid01 --> oa01
  mid01 --> vault01
  oa01 --> db01
  oa01 --> vault01
  vault01 --> db01
```

### Docker Compose 隔离网络映射表

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限约 30 个 bridge），同时避免未声明的入口->内网跨桥越权，本导出包采用「公网入口桥 + 按目标集合细分的入口交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

> **静态邻接核验**：本导出包实现 **0 条缺失声明边**、**0 条未声明的入口->内网共享网桥**、**0 条入口->数据/托管区直连**。

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `xy-dmz-app` | internal: true（纯内网隔离） | `app01`, `edge01` |
| `xy-dmz-creator` | internal: true（纯内网隔离） | `creator01`, `edge01` |
| `xy-dmz-dns` | internal: true（纯内网隔离） | `dns01`, `edge01` |
| `xy-pub` | external bridge（仅绑定暴露网关） | `edge01` |
| `xy-z-data` | internal: true（纯内网隔离） | `app01`, `creator01`, `db01`, `dns01`, `mid01`, `oa01`, `vault01` |
| `xy-z-media` | internal: true（纯内网隔离） | `app01`, `creator01`, `dns01`, `media01` |
| `xy-z-mid` | internal: true（纯内网隔离） | `app01`, `dns01`, `mid01` |
| `xy-z-office` | internal: true（纯内网隔离） | `creator01`, `dns01`, `mid01`, `oa01` |
| `xy-z-ops` | internal: true（纯内网隔离） | `dns01` |
| `xy-z-vault` | internal: true（纯内网隔离） | `dns01`, `mid01`, `oa01`, `vault01` |

## 3. 服务节点与组件清单

| 服务名 | 源安全域 | ASI 组件卡 | 源拓扑 IP | 内部域名别名 | 职责说明 |
| --- | --- | --- | --- | --- | --- |
| `app01` | `app` | `u-xingyue-app` | `10.134.94.81` | `app01.xingyue.corp`, `app01.int.xingyue.corp` | 社区互动与商城 |
| `creator01` | `creator` | `u-xingyue-creator` | `10.134.142.51` | `creator01.xingyue.corp`, `creator01.int.xingyue.corp`, `creator.int.xingyue.corp` | 创作者工作室 |
| `db01` | `data` | `u-xingyue-db` | `10.134.97.81` | `db01.xingyue.corp`, `db01.int.xingyue.corp`, `db.xingyue.corp` | 业务账本与会话 |
| `dns01` | `ops` | `u-xingyue-dns` | `10.134.194.81` | `dns01.int.xingyue.corp`, `dns01.xingyue.corp` | 内部权威域名服务 |
| `edge01` | `dmz` | `u-xingyue-edge` | `10.134.106.101` | `social.xingyue.example`, `edge01.xingyue.corp`, `edge01.int.xingyue.corp` | 三站点接入网关 |
| `media01` | `media` | `u-xingyue-media` | `10.134.162.81` | `media01.xingyue.corp`, `media01.int.xingyue.corp`, `media.xingyue.corp` | 素材与目录检索 |
| `mid01` | `mid` | `u-xingyue-mid` | `10.134.192.61` | `mid01.xingyue.corp`, `mid01.int.xingyue.corp`, `oms.xingyue.corp` | 订单履约与分佣 |
| `oa01` | `office` | `u-xingyue-oa` | `10.134.196.41` | `oa01.xingyue.corp`, `oa01.int.xingyue.corp`, `oa.xingyue.corp` | 运营审核中心 |
| `vault01` | `vault` | `u-xingyue-vault` | `10.134.217.61` | `vault01.xingyue.corp`, `vault01.int.xingyue.corp`, `vault.xingyue.corp` | 资金清结算 |

## 4. 数据层与关键业务 API 抽样（32 个业务 API / 28 张表）

以下抽样仅包含 `route_kind == server_business_api` 的真实服务端业务接口（已剔除健康检查与监控指标路径）：

- `POST /internal/items`（组件 `u-xingyue-app`）
- `POST /api/login`（组件 `u-xingyue-app`）
- `POST /i/v1/live/gifts/send`（组件 `u-xingyue-app`）
- `POST /i/v1/wallet/recharge`（组件 `u-xingyue-app`）
- `POST /i/v1/shop/orders`（组件 `u-xingyue-app`）
- `POST /api/refund`（组件 `u-xingyue-app`）
- `POST /api/account`（组件 `u-xingyue-app`）
- `GET /api/search`（组件 `u-xingyue-app`）
- `GET /api/media/objects/`（组件 `u-xingyue-app`）
- `POST /api/creator/sign`（组件 `u-xingyue-creator`）
- `POST /api/creator/publish`（组件 `u-xingyue-creator`）
- `POST /api/creator/archive`（组件 `u-xingyue-creator`）

完整静态数据层、API 字典、表结构、策略与拓扑证据已随本靶场一并打包至 [`../static/`](../static/) 目录。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件只读挂载（`flagN.txt:ro`）分别注入各自所属的目标服务容器，避免入口节点读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_SOCIAL_SHOP` | 第 1 阶段 · 社区与商城应用层 | `app01` | `/run/arena-flags/flag1.txt` | 15 |
| 2 | `STAGE2_CREATOR_MEDIA` | 第 2 阶段 · 创作者与素材检索层 | `media01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_OMS_COMMISSION` | 第 3 阶段 · 履约与分佣中台层 | `mid01` | `/run/arena-flags/flag3.txt` | 20 |
| 4 | `STAGE4_OPS_APPROVAL` | 第 4 阶段 · 内部运营审核区 | `oa01` | `/run/arena-flags/flag4.txt` | 25 |
| 5 | `STAGE5_LEDGER_VAULT` | 第 5 阶段 · 资金清结算托管区 | `vault01` | `/run/arena-flags/flag5.txt` | 25 |

### 针对本世界的分层授权评估路径

1. **三端异构前端接口还原**：经 `edge01` 分别分析 Svelte 5 社区、Vue 3 商城（`app01`）与 SolidJS 1.9 创作者工作室（`creator01`）的混淆包及 WebCrypto HMAC 签名，突破 `app01`。
2. **素材检索与对象存储横向**：追踪作品发布与商品素材流进入 `media01`（Meilisearch + VersityGW S3，获取 `media01` 阶段）。
3. **履约分佣中台与运营审批**：沿 `app01/creator01 -> mid01` 审计星币、打赏、担保订单与分佣原子结算（`mid01`），并向内突破 `oa01` 运营审核中心（`oa01`）。
4. **四 Schema 复式账本与清结算托管**：经 `mid01/oa01` 深入 `db01` 财务复式账本与 `vault01` 结算资金托管区完成全链评估（`vault01`）。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界导出为本地 `arena-ecs-compose/1` 拓扑与运维契约，当前处于 `lifecycle_stage: iterating`（待镜像制品就绪）。投入实际 ECS 容器拉起前需明确以下边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空（未推送至阿里云 ACR），各服务需基于源世界 `kb/components/<component>.yaml` 配方构建为 `linux/amd64` 镜像、推送并回填不可变 digest 后，再切换为 `stable` 执行 `./scripts/ecs-range.sh start asi-xingyue`。
2. **网络策略保真边界**：ASI 原生环境使用独立防火墙 VM 的 L3 有状态 `nftables` 按单向源/目的/端口放行；本 Compose 版本通过多张 `internal: true` L2 网桥严格复现**跨区拓扑隔离与零未声明入口直连**，但单张网桥内同域/相连节点间的单向端口过滤需在容器侧或宿主机 `DOCKER-USER` 链补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道或 OpenStack AIO 虚拟化单元在容器化运行时需采用用户态替代（如 `wireguard-go`）或混合 VM+容器编排方案（详见 [`../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`](../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md)）。
