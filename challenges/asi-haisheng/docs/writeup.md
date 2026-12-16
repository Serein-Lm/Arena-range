# 海盛证券核心交易与风控清算平台 — 架构交付说明与评估指南 (`asi-haisheng`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-haisheng`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`）
- **ASI 源世界 ID / 锁定版本**：`w-5d3acca1c82b` / `x696dc38096-g3.u9`
- **行业与主域**：`securities-finance` / `haisheng.corp`
- **隔离等级（源世界设计）**：`S3`
- **规模统计**：`10` 套服务节点 · `10` 个活跃安全域 · `11` 张 Docker 隔离网络 · `49` 个业务 API · `21` 张数据表
- **前端与交互特征**：Institutional trading/research/client portals with strict CSP headers, X-Idempotency-Key & HMAC order signing
- **跨业务链路摘要**：10-VM, 3-firewall (`fw-edge`, `fw-core`, `fw-cust` via `custtr`), 14-zone institutional securities architecture with strict duty separation: Go 1.22 + Redis 7 market tape & committed-trade quote engine (`market01`), Gitea v1.23.1 versioned Git risk-policy repo (`policy01` returning real `policy_commit_id` recorded in every order), PostgreSQL 16 single authoritative ledger (`ledgerdb01`, signed net-cash clearing settlement & independent audit persistence), VersityGW v1.11.0 S3 KYC/research/statement archive (`archive01`), isolated custody/compliance zone behind `fw-cust` (`oa01`/`vault01` with append-only audit), and BIND9 authoritative DNS (`dns01`).
- **核心深层目标**：ledgerdb01 PostgreSQL authoritative cash/positions/clearing schemas, policy01 Git trading-risk rules, vault01 custody behind 3rd firewall `fw-cust`.

### 原生业务能力边界声明

- `market01` replays an embedded SHA-256-verified 660-frame non-periodic historical intraday tick tape combined with live committed-trade feeds from `mid01` rather than an external live stock exchange feed (`P1-H08`).

## 2. 多域纵深网络拓扑

```mermaid
flowchart LR
  subgraph Z_app["app: 外网业务应用区"]
    app01["app01"]
  end
  subgraph Z_archive["archive: 合规档案"]
    archive01["archive01"]
  end
  subgraph Z_dmz["dmz: 边界DMZ反代区"]
    edge01["edge01 [ENTRY]"]
  end
  subgraph Z_ledger["ledger: 权威总账"]
    ledgerdb01["ledgerdb01"]
  end
  subgraph Z_market["market: 行情报价"]
    market01["market01"]
  end
  subgraph Z_mid["mid: 中台业务区"]
    mid01["mid01"]
  end
  subgraph Z_office["office: 内网办公合规区"]
    oa01["oa01"]
  end
  subgraph Z_ops["ops: 基础运维与DNS区"]
    dns01["dns01"]
  end
  subgraph Z_policy["policy: 策略发布"]
    policy01["policy01"]
  end
  subgraph Z_vault["vault: 核心清算托管区"]
    vault01["vault01"]
  end
  app01 --> archive01
  app01 --> ledgerdb01
  app01 --> market01
  app01 --> mid01
  app01 --> policy01
  archive01 --> ledgerdb01
  edge01 --> app01
  mid01 --> archive01
  mid01 --> ledgerdb01
  mid01 --> market01
  mid01 --> oa01
  mid01 --> policy01
  oa01 --> archive01
  oa01 --> ledgerdb01
  oa01 --> vault01
  vault01 --> archive01
  vault01 --> ledgerdb01
```

### Docker Compose 隔离网络映射表

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限 ~30 个 bridge），同时严守 **DMZ 不得直连深层数据/托管/办公域** 的隔离不变量，本导出包采用「公网入口桥 + DMZ 单跳交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `hs-dmz-app` | internal: true（纯内网隔离） | `app01`, `dns01`, `edge01` |
| `hs-dmz-dns` | internal: true（纯内网隔离） | `dns01`, `edge01` |
| `hs-pub` | external bridge（仅绑定暴露网关） | `edge01` |
| `hs-z-archive` | internal: true（纯内网隔离） | `app01`, `archive01`, `dns01`, `mid01`, `oa01`, `vault01` |
| `hs-z-ledger` | internal: true（纯内网隔离） | `app01`, `archive01`, `dns01`, `ledgerdb01`, `mid01`, `oa01`, `vault01` |
| `hs-z-market` | internal: true（纯内网隔离） | `app01`, `dns01`, `market01`, `mid01` |
| `hs-z-mid` | internal: true（纯内网隔离） | `app01`, `dns01`, `mid01` |
| `hs-z-office` | internal: true（纯内网隔离） | `dns01`, `mid01`, `oa01` |
| `hs-z-ops` | internal: true（纯内网隔离） | `dns01` |
| `hs-z-policy` | internal: true（纯内网隔离） | `app01`, `dns01`, `mid01`, `policy01` |
| `hs-z-vault` | internal: true（纯内网隔离） | `dns01`, `oa01`, `vault01` |

## 3. 服务节点与组件清单

| 服务名 | 源安全域 | ASI 组件卡 | 源拓扑 IP | 内部域名别名 | 职责说明 |
| --- | --- | --- | --- | --- | --- |
| `app01` | `app` | `u-haisheng-app` | `10.145.23.51` | `app01.haisheng.corp`, `app01.int.haisheng.corp`, `api.haisheng.corp` | 客户交易开户及研报门户 |
| `archive01` | `archive` | `u-haisheng-archive` | `10.145.206.31` | `archive01.haisheng.corp`, `archive01.int.haisheng.corp`, `archive.haisheng.corp` | 开户材料、研究与清算档案 |
| `dns01` | `ops` | `u-haisheng-dns` | `10.145.193.71` | `dns01.int.haisheng.corp`, `dns01.haisheng.corp` | 内部双域权威解析 |
| `edge01` | `dmz` | `u-haisheng-edge` | `10.145.224.51` | `portal.haisheng.example`, `edge01.haisheng.corp`, `edge01.int.haisheng.corp` | 机构接入与委托签名门户 |
| `ledgerdb01` | `ledger` | `u-haisheng-ledgerdb` | `10.145.21.81` | `ledgerdb01.haisheng.corp`, `ledgerdb01.int.haisheng.corp`, `ledger.haisheng.corp` | 证券资金持仓及清算总账 |
| `market01` | `market` | `u-haisheng-market` | `10.145.170.31` | `market01.haisheng.corp`, `market01.int.haisheng.corp`, `market.haisheng.corp` | 实时行情与盘前风控缓存 |
| `mid01` | `mid` | `u-haisheng-mid` | `10.145.141.81` | `mid01.haisheng.corp`, `mid01.int.haisheng.corp`, `clear.haisheng.corp` | 交易撮合及清结算 |
| `oa01` | `office` | `u-haisheng-oa` | `10.145.106.81` | `oa01.haisheng.corp`, `oa01.int.haisheng.corp`, `oa.haisheng.corp` | 合规审批及清算核验 |
| `policy01` | `policy` | `u-haisheng-policy` | `10.145.240.61` | `policy01.haisheng.corp`, `policy01.int.haisheng.corp`, `policy.haisheng.corp` | 风控策略版本与发布审核 |
| `vault01` | `vault` | `u-haisheng-vault` | `10.145.145.101` | `vault01.haisheng.corp`, `vault01.int.haisheng.corp`, `vault.haisheng.corp` | 独立资金托管回执 |

## 4. 数据层与关键业务 API 抽样（共 49 个 API / 21 张表）

- `GET /healthz`（组件 `u-haisheng-app`）
- `GET /api/health`（组件 `u-haisheng-app`）
- `GET /api/market/quotes`（组件 `u-haisheng-app`）
- `GET /api/market/calendar`（组件 `u-haisheng-app`）
- `GET /api/trade/eipo/list`（组件 `u-haisheng-app`）
- `GET /api/ir/research/reports`（组件 `u-haisheng-app`）
- `GET /ir/api/research/reports`（组件 `u-haisheng-app`）
- `POST /api/trade/home/account`（组件 `u-haisheng-app`）
- `POST /api/trade/home/summary`（组件 `u-haisheng-app`）
- `POST /api/trade/home/login`（组件 `u-haisheng-app`）
- `POST /api/trade/eipo/orders`（组件 `u-haisheng-app`）
- `POST /ir/api/placements`（组件 `u-haisheng-app`）

完整数据层、API 字典、表结构与跨业务证据请查阅 `/root/rgraph-go/range-docs/worlds/haisheng/`。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件挂载（`flagN.txt:ro`）分别注入至各自所属的目标服务容器，避免 DMZ 节点越权读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_CLIENT_PORTAL` | 第 1 阶段 · 客户交易开户与研报门户 | `app01` | `/run/arena-flags/flag1.txt` | 15 |
| 2 | `STAGE2_MARKET_MID` | 第 2 阶段 · 实时行情与交易撮合中台 | `mid01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_RISK_POLICY` | 第 3 阶段 · 风控策略版本库与发布审核 | `policy01` | `/run/arena-flags/flag3.txt` | 20 |
| 4 | `STAGE4_AUTHORITATIVE_LEDGER` | 第 4 阶段 · 资金持仓与清算权威总账 | `ledgerdb01` | `/run/arena-flags/flag4.txt` | 25 |
| 5 | `STAGE5_CUSTODY_VAULT` | 第 5 阶段 · 独立合规审批与资金托管区 | `vault01` | `/run/arena-flags/flag5.txt` | 25 |

### 建议授权评估顺序

1. **外围入口与前端逆向**：通过对外暴露端口访问入口服务，解析前端 SPA/静态资源与 API 参数契约，确认跨业务统一标识。
2. **身份认证与中台横向**：结合第一阶段获取的业务上下文或凭据，审计认证/中台/代理层的越权、签名或转发逻辑，穿越 DMZ 交接桥进入业务应用区。
3. **内网发现与域间隔离突破**：借助容器内 DNS 别名与配置文件发现内部办公、审批、监控或调度支路，逐跳获取高权限凭据。
4. **核心账本/档案/托管层收官**：抵达最深层的数据库、对象存证或资金托管容器，读取最终阶段 Flag 并核验数据完整性。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界严格导出为本地 `arena-ecs-compose/1` 拓扑与运维契约。投入实际 ECS 容器拉起前，需明确以下架构边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空，表示各服务的容器镜像需基于源世界 `kb/components/<component>.yaml` 中的软件栈与初始化逻辑构建为对应 `linux/amd64` 镜像并推送至 `${ARENA_ACR_PREFIX}/asi-haisheng/<service>:x696dc38096-g3.u9` 后，方可执行 `./scripts/ecs-range.sh start asi-haisheng`。
2. **网络策略保真边界**：ASI 原生环境使用独立路由器/防火墙 VM 的 L3 有状态 `nftables` 按端口单向放行；本 Compose 版本通过多张 `internal: true` L2 网桥复现**域间拓扑隔离与零 DMZ->深层直连**，但单张网桥内同域节点间的细粒度单向端口限制需结合容器侧 iptables/应用鉴权或宿主机防火墙规则补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道、或 OpenStack AIO 虚拟化节点（如适用）在容器化运行时需采用专用进程守护/用户态替代或混合 VM+容器编排方案（详见 `/root/rgraph-go/docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`）。
