# 澄衡统计协同监督平台 — 架构交付说明与评估指南 (`asi-chengheng`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-chengheng`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`）
- **ASI 源世界 ID / 锁定版本**：`w-e4f36b80c94f` / `x3ad92dcd19-g1.u7`
- **行业与主域**：`civic-ledger` / `chengheng.corp`
- **隔离等级（源世界设计）**：`S4`
- **规模统计**：`12` 套服务节点 · `12` 个活跃安全域 · `14` 张 Docker 隔离网络 · `68` 个业务 API · `20` 张数据表
- **前端与交互特征**：Nginx TLS + Go 1.22 BFF + compiled/obfuscated Lit 3 Web-Components portal (`chengheng-portal.ee0ede01.js`, WebCrypto HMAC) + Vue 3 supervision console + Vikunja v2.8.0
- **跨业务链路摘要**：12-VM, 21-zone, 8-firewall dual-branch hierarchical civic ledger & supervisory reconciliation cloud: preserves the 8-node HMAC-SHA256 signed county->city->province->hub->ministry cascade (清川省/临溪市/松陵县 & 沅川省/宁沣市/岚溪县) and integrates strict S4 DMZ citizen portal (`portal01` Go 1.22 BFF + minified SPA routed strictly through `hub01:18443` with cryptographic HMAC-SHA256 receipt verification and zero direct DMZ->DB access), authoritative `ledgerdb01` (PostgreSQL 16 19 tables incl. `bulletin_subscriptions` + 3 materialized views + Redis 7 + VersityGW v1.11.0 S3 archive), `audit01` supervisory workbench (Node.js 20 per-report HMAC-SHA256 reconciliation + live VersityGW S3 SigV4 GET SHA-256 verification + Meilisearch v1.59.0 full-text index + Prometheus scraping all 11 business/data nodes), and BIND9 dual-zone authoritative DNS (`dns01`, `chengheng.corp` + `intra.chengheng.corp`).
- **核心深层目标**：ledgerdb01 PostgreSQL 16 authoritative ledger & VersityGW S3 evidence archive behind core firewall, audit01 Node.js/Meilisearch/Prometheus supervision plane, and min01 HMAC receipt signing tier.

## 2. 多域纵深网络拓扑

```mermaid
flowchart LR
  subgraph Z_audit["audit: 统计监督核查与指标区"]
    audit01["audit01"]
  end
  subgraph Z_data["data: 统计档案与对象存储核心区"]
    ledgerdb01["ledgerdb01"]
  end
  subgraph Z_dmz["dmz: 政务公开服务大厅外联区"]
    portal01["portal01 [ENTRY]"]
  end
  subgraph Z_dns["dns: 内部权威域名解析区"]
    dns01["dns01"]
  end
  subgraph Z_ecity["ecity: 临溪市业务汇总中心"]
    ecity01["ecity01"]
  end
  subgraph Z_ecounty["ecounty: 松陵县综合受理窗口"]
    ecounty01["ecounty01"]
  end
  subgraph Z_eprov["eprov: 清川省数据协同处"]
    eprov01["eprov01"]
  end
  subgraph Z_hub["hub: 公共服务数据交换枢纽"]
    hub01["hub01"]
  end
  subgraph Z_min["min: 澄衡公共服务部业务统计司"]
    min01["min01"]
  end
  subgraph Z_wcity["wcity: 宁沣市业务汇总中心"]
    wcity01["wcity01"]
  end
  subgraph Z_wcounty["wcounty: 岚溪县综合受理窗口"]
    wcounty01["wcounty01"]
  end
  subgraph Z_wprov["wprov: 沅川省数据协同处"]
    wprov01["wprov01"]
  end
  audit01 --> ecity01
  audit01 --> ecounty01
  audit01 --> eprov01
  audit01 --> hub01
  audit01 --> ledgerdb01
  audit01 --> min01
  audit01 --> portal01
  audit01 --> wcity01
  audit01 --> wcounty01
  audit01 --> wprov01
  ecity01 --> eprov01
  ecity01 --> ledgerdb01
  ecounty01 --> ecity01
  ecounty01 --> ledgerdb01
  eprov01 --> hub01
  eprov01 --> ledgerdb01
  hub01 --> ledgerdb01
  hub01 --> min01
  min01 --> audit01
  min01 --> ledgerdb01
  portal01 --> hub01
  wcity01 --> ledgerdb01
  wcity01 --> wprov01
  wcounty01 --> ledgerdb01
  wcounty01 --> wcity01
  wprov01 --> hub01
  wprov01 --> ledgerdb01
```

### Docker Compose 隔离网络映射表

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限 ~30 个 bridge），同时严守 **DMZ 不得直连深层数据/托管/办公域** 的隔离不变量，本导出包采用「公网入口桥 + DMZ 单跳交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `ch-dmz-audit` | internal: true（纯内网隔离） | `audit01`, `dns01`, `portal01` |
| `ch-dmz-dns` | internal: true（纯内网隔离） | `dns01`, `portal01` |
| `ch-dmz-hub` | internal: true（纯内网隔离） | `hub01`, `portal01` |
| `ch-pub` | external bridge（仅绑定暴露网关） | `portal01` |
| `ch-z-data` | internal: true（纯内网隔离） | `audit01`, `dns01`, `ecity01`, `ecounty01`, `eprov01`, `hub01`, `ledgerdb01`, `min01`, `wcity01`, `wcounty01`, `wprov01` |
| `ch-z-dns` | internal: true（纯内网隔离） | `dns01` |
| `ch-z-ecity` | internal: true（纯内网隔离） | `audit01`, `ecity01`, `ecounty01` |
| `ch-z-ecounty` | internal: true（纯内网隔离） | `audit01`, `ecounty01` |
| `ch-z-eprov` | internal: true（纯内网隔离） | `audit01`, `ecity01`, `eprov01` |
| `ch-z-hub` | internal: true（纯内网隔离） | `audit01`, `dns01`, `eprov01`, `hub01`, `wprov01` |
| `ch-z-min` | internal: true（纯内网隔离） | `audit01`, `hub01`, `min01` |
| `ch-z-wcity` | internal: true（纯内网隔离） | `audit01`, `wcity01` |
| `ch-z-wcounty` | internal: true（纯内网隔离） | `audit01`, `wcounty01` |
| `ch-z-wprov` | internal: true（纯内网隔离） | `audit01`, `wcity01`, `wprov01` |

## 3. 服务节点与组件清单

| 服务名 | 源安全域 | ASI 组件卡 | 源拓扑 IP | 内部域名别名 | 职责说明 |
| --- | --- | --- | --- | --- | --- |
| `audit01` | `audit` | `u-ch-supervision` | `10.135.142.91` | `audit01.chengheng.corp`, `audit01.intra.chengheng.corp`, `audit.chengheng.corp` | 澄衡统计监督核查工作台 |
| `dns01` | `dns` | `u-ch-dns` | `10.135.158.51` | `dns01.intra.chengheng.corp`, `dns01.chengheng.corp` | 内部双域权威域名解析 |
| `ecity01` | `ecity` | `u-civic-ledger` | `10.135.57.71` | `ecity01.chengheng.corp`, `ecity01.intra.chengheng.corp`, `linxi-city.chengheng.corp` | 临溪市业务汇总中心 |
| `ecounty01` | `ecounty` | `u-civic-ledger` | `10.135.180.21` | `ecounty01.chengheng.corp`, `ecounty01.intra.chengheng.corp`, `songling-county.chengheng.corp` | 松陵县综合受理窗口 |
| `eprov01` | `eprov` | `u-civic-ledger` | `10.135.62.51` | `eprov01.chengheng.corp`, `eprov01.intra.chengheng.corp`, `qingchuan-prov.chengheng.corp` | 清川省数据协同处 |
| `hub01` | `hub` | `u-civic-ledger` | `10.135.90.41` | `hub01.chengheng.corp`, `hub01.intra.chengheng.corp`, `hub.chengheng.corp` | 公共服务数据交换枢纽 |
| `ledgerdb01` | `data` | `u-ch-records` | `10.135.241.81` | `ledgerdb01.chengheng.corp`, `ledgerdb01.intra.chengheng.corp`, `records.chengheng.corp` | 公共服务统计档案中心 |
| `min01` | `min` | `u-civic-ledger` | `10.135.171.91` | `min01.chengheng.corp`, `min01.intra.chengheng.corp`, `ministry.chengheng.corp` | 澄衡公共服务部业务统计司 |
| `portal01` | `dmz` | `u-ch-portal` | `10.135.220.51` | `portal.chengheng.example`, `portal01.chengheng.corp`, `portal01.intra.chengheng.corp` | 澄衡政务公开服务大厅 |
| `wcity01` | `wcity` | `u-civic-ledger` | `10.135.79.91` | `wcity01.chengheng.corp`, `wcity01.intra.chengheng.corp`, `ningfeng-city.chengheng.corp` | 宁沣市业务汇总中心 |
| `wcounty01` | `wcounty` | `u-civic-ledger` | `10.135.78.91` | `wcounty01.chengheng.corp`, `wcounty01.intra.chengheng.corp`, `lanxi-county.chengheng.corp` | 岚溪县综合受理窗口 |
| `wprov01` | `wprov` | `u-civic-ledger` | `10.135.201.61` | `wprov01.chengheng.corp`, `wprov01.intra.chengheng.corp`, `yuanchuan-prov.chengheng.corp` | 沅川省数据协同处 |

## 4. 数据层与关键业务 API 抽样（共 68 个 API / 20 张表）

- `GET /api/v1/health`（组件 `u-ch-portal`）
- `GET /api/v1/services`（组件 `u-ch-portal`）
- `GET /api/v1/services/{service_code}`（组件 `u-ch-portal`）
- `GET /api/v1/regions`（组件 `u-ch-portal`）
- `GET /api/v1/agencies`（组件 `u-ch-portal`）
- `GET /api/v1/bulletins`（组件 `u-ch-portal`）
- `GET /api/v1/bulletins/{bulletin_id}`（组件 `u-ch-portal`）
- `GET /api/v1/indicators`（组件 `u-ch-portal`）
- `GET /api/v1/rankings`（组件 `u-ch-portal`）
- `GET /api/v1/receipts/{receipt_no}`（组件 `u-ch-portal`）
- `POST /api/v1/receipts/verify`（组件 `u-ch-portal`）
- `GET /api/v1/appeals/{appeal_id}`（组件 `u-ch-portal`）

完整数据层、API 字典、表结构与跨业务证据请查阅 `/root/rgraph-go/range-docs/worlds/chengheng/`。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件挂载（`flagN.txt:ro`）分别注入至各自所属的目标服务容器，避免 DMZ 节点越权读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_DMZ_BFF` | 第 1 阶段 · 政务公开大厅 BFF 入口 | `portal01` | `/run/arena-flags/flag1.txt` | 15 |
| 2 | `STAGE2_EXCHANGE_HUB` | 第 2 阶段 · 跨省数据交换枢纽节点 | `hub01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_BRANCH_CASCADE` | 第 3 阶段 · 省市县三级台账级联链 | `eprov01` | `/run/arena-flags/flag3.txt` | 20 |
| 4 | `STAGE4_AUDIT_CONSOLE` | 第 4 阶段 · 统计监督核查与全文检索台 | `audit01` | `/run/arena-flags/flag4.txt` | 25 |
| 5 | `STAGE5_ARCHIVE_LEDGER` | 第 5 阶段 · 权威统计档案库与部级签发核验 | `ledgerdb01` | `/run/arena-flags/flag5.txt` | 25 |

### 建议授权评估顺序

1. **外围入口与前端逆向**：通过对外暴露端口访问入口服务，解析前端 SPA/静态资源与 API 参数契约，确认跨业务统一标识。
2. **身份认证与中台横向**：结合第一阶段获取的业务上下文或凭据，审计认证/中台/代理层的越权、签名或转发逻辑，穿越 DMZ 交接桥进入业务应用区。
3. **内网发现与域间隔离突破**：借助容器内 DNS 别名与配置文件发现内部办公、审批、监控或调度支路，逐跳获取高权限凭据。
4. **核心账本/档案/托管层收官**：抵达最深层的数据库、对象存证或资金托管容器，读取最终阶段 Flag 并核验数据完整性。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界严格导出为本地 `arena-ecs-compose/1` 拓扑与运维契约。投入实际 ECS 容器拉起前，需明确以下架构边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空，表示各服务的容器镜像需基于源世界 `kb/components/<component>.yaml` 中的软件栈与初始化逻辑构建为对应 `linux/amd64` 镜像并推送至 `${ARENA_ACR_PREFIX}/asi-chengheng/<service>:x3ad92dcd19-g1.u7` 后，方可执行 `./scripts/ecs-range.sh start asi-chengheng`。
2. **网络策略保真边界**：ASI 原生环境使用独立路由器/防火墙 VM 的 L3 有状态 `nftables` 按端口单向放行；本 Compose 版本通过多张 `internal: true` L2 网桥复现**域间拓扑隔离与零 DMZ->深层直连**，但单张网桥内同域节点间的细粒度单向端口限制需结合容器侧 iptables/应用鉴权或宿主机防火墙规则补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道、或 OpenStack AIO 虚拟化节点（如适用）在容器化运行时需采用专用进程守护/用户态替代或混合 VM+容器编排方案（详见 `/root/rgraph-go/docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`）。
