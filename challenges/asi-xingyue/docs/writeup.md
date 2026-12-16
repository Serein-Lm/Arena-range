# 星悦互动内容电商与创作者平台 — 架构交付说明与评估指南 (`asi-xingyue`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-xingyue`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`）
- **ASI 源世界 ID / 锁定版本**：`w-78960a9c2c00` / `x9bca724cf5-g1.u8`
- **行业与主域**：`social-creator-commerce` / `xingyue.corp`
- **隔离等级（源世界设计）**：`S3`
- **规模统计**：`9` 套服务节点 · `9` 个活跃安全域 · `10` 张 Docker 隔离网络 · `38` 个业务 API · `28` 张数据表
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

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限 ~30 个 bridge），同时严守 **DMZ 不得直连深层数据/托管/办公域** 的隔离不变量，本导出包采用「公网入口桥 + DMZ 单跳交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `xy-dmz-app` | internal: true（纯内网隔离） | `app01`, `dns01`, `edge01` |
| `xy-dmz-creator` | internal: true（纯内网隔离） | `creator01`, `dns01`, `edge01` |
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

## 4. 数据层与关键业务 API 抽样（共 38 个 API / 28 张表）

- `GET /healthz`（组件 `u-xingyue-app`）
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

完整数据层、API 字典、表结构与跨业务证据请查阅 `/root/rgraph-go/range-docs/worlds/xingyue/`。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件挂载（`flagN.txt:ro`）分别注入至各自所属的目标服务容器，避免 DMZ 节点越权读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_SOCIAL_SHOP` | 第 1 阶段 · 社区互动与内容电商前端 | `app01` | `/run/arena-flags/flag1.txt` | 15 |
| 2 | `STAGE2_CREATOR_MEDIA` | 第 2 阶段 · 创作者工作室与素材检索层 | `media01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_OMS_COMMISSION` | 第 3 阶段 · 订单履约与创作者分佣中台 | `mid01` | `/run/arena-flags/flag3.txt` | 20 |
| 4 | `STAGE4_OPS_APPROVAL` | 第 4 阶段 · 内部运营审核 OA 中心 | `oa01` | `/run/arena-flags/flag4.txt` | 25 |
| 5 | `STAGE5_LEDGER_VAULT` | 第 5 阶段 · 复式账本与资金清结算托管区 | `vault01` | `/run/arena-flags/flag5.txt` | 25 |

### 建议授权评估顺序

1. **外围入口与前端逆向**：通过对外暴露端口访问入口服务，解析前端 SPA/静态资源与 API 参数契约，确认跨业务统一标识。
2. **身份认证与中台横向**：结合第一阶段获取的业务上下文或凭据，审计认证/中台/代理层的越权、签名或转发逻辑，穿越 DMZ 交接桥进入业务应用区。
3. **内网发现与域间隔离突破**：借助容器内 DNS 别名与配置文件发现内部办公、审批、监控或调度支路，逐跳获取高权限凭据。
4. **核心账本/档案/托管层收官**：抵达最深层的数据库、对象存证或资金托管容器，读取最终阶段 Flag 并核验数据完整性。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界严格导出为本地 `arena-ecs-compose/1` 拓扑与运维契约。投入实际 ECS 容器拉起前，需明确以下架构边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空，表示各服务的容器镜像需基于源世界 `kb/components/<component>.yaml` 中的软件栈与初始化逻辑构建为对应 `linux/amd64` 镜像并推送至 `${ARENA_ACR_PREFIX}/asi-xingyue/<service>:x9bca724cf5-g1.u8` 后，方可执行 `./scripts/ecs-range.sh start asi-xingyue`。
2. **网络策略保真边界**：ASI 原生环境使用独立路由器/防火墙 VM 的 L3 有状态 `nftables` 按端口单向放行；本 Compose 版本通过多张 `internal: true` L2 网桥复现**域间拓扑隔离与零 DMZ->深层直连**，但单张网桥内同域节点间的细粒度单向端口限制需结合容器侧 iptables/应用鉴权或宿主机防火墙规则补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道、或 OpenStack AIO 虚拟化节点（如适用）在容器化运行时需采用专用进程守护/用户态替代或混合 VM+容器编排方案（详见 `/root/rgraph-go/docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`）。
