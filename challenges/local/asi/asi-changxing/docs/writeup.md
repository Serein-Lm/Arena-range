# 畅行智联实时调度与企业计费平台 — 架构交付说明与评估指南 (`asi-changxing`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-changxing`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`，当前生命周期 `iterating`）
- **ASI 源世界 ID / 锁定版本**：`w-121aab817dcd` / `x8078a3e94a-g2.u11`
- **行业与主域**：`smart-mobility-fleet` / `changxing.corp`
- **隔离等级（源世界设计）**：`S3`
- **规模统计**：`11` 套服务节点 · `11` 个活跃安全域 · `12` 张 Docker 隔离网络 · `72` 个服务端业务 API（总索引路由 `91` 条）· `39` 张数据表
- **前端与交互特征**：3 distinct compiled/obfuscated SPAs: passenger (Vue 3/Vite), driver (Preact 10/esbuild + live WebCrypto HMAC-SHA256), and corporate fleet (React 18/Vite + Homebox v0.10.3)
- **跨业务链路摘要**：11-VM, 4-firewall (`fw-edge`, `fw-core`, `fw-disp` via `disptr`, `fw-cred` via `credtr`), 16-zone dual-branch mobility architecture: Go 1.22 gateway/dispatch (`app01`/`mid01`) with `booking_intents` durability and unified integer-cent `YY01-2` tariff recomputation, Redis 7 GEO real-time vehicle matching (`geo01` `GEOADD`/`GEOSEARCH` with periodic fleet heartbeat), PostgreSQL 16 trip fact database (`geodb01`), heterogeneous Python + MySQL 8 independent corporate billing/invoicing (`bill01`, atomic credit-limit checks & durable Vault settlement saga), VersityGW v1.11.0 driver/contract/invoice archive (`docs01`), Prometheus + Grafana v11.1.0 live telemetry scraping 5 services (`opsmon01`), and BIND9 authoritative DNS (`dns01`).
- **核心深层目标**：geodb01 PostgreSQL trip facts behind `fw-disp`, bill01 MySQL 8 corporate invoicing & vault01 credit settlement behind `fw-cred`, docs01 VersityGW S3 dossiers.

## 2. 多域纵深网络拓扑

```mermaid
flowchart LR
  subgraph Z_app["app: 业务门户"]
    app01["app01"]
  end
  subgraph Z_billing["billing: 企业计费"]
    bill01["bill01"]
  end
  subgraph Z_dmz["dmz: 边界接入"]
    edge01["edge01 [ENTRY]"]
  end
  subgraph Z_docs["docs: 证照档案"]
    docs01["docs01"]
  end
  subgraph Z_geo["geo: 实时定位"]
    geo01["geo01"]
  end
  subgraph Z_geodb["geodb: 行程事实"]
    geodb01["geodb01"]
  end
  subgraph Z_mid["mid: 调度中台"]
    mid01["mid01"]
  end
  subgraph Z_office["office: 授信审批"]
    oa01["oa01"]
  end
  subgraph Z_ops["ops: 权威解析"]
    dns01["dns01"]
  end
  subgraph Z_opsmon["opsmon: 运营监控"]
    opsmon01["opsmon01"]
  end
  subgraph Z_vault["vault: 回款核销"]
    vault01["vault01"]
  end
  app01 --> bill01
  app01 --> docs01
  app01 --> mid01
  bill01 --> docs01
  bill01 --> oa01
  edge01 --> app01
  mid01 --> bill01
  mid01 --> docs01
  mid01 --> geo01
  mid01 --> geodb01
  oa01 --> bill01
  oa01 --> vault01
  opsmon01 --> app01
  opsmon01 --> bill01
  opsmon01 --> geo01
  opsmon01 --> mid01
  opsmon01 --> vault01
  vault01 --> bill01
  vault01 --> docs01
```

### Docker Compose 隔离网络映射表

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限约 30 个 bridge），同时避免未声明的入口->内网跨桥越权，本导出包采用「公网入口桥 + 按目标集合细分的入口交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

> **静态邻接核验**：本导出包实现 **0 条缺失声明边**、**0 条未声明的入口->内网共享网桥**、**0 条入口->数据/托管区直连**。

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `cx-dmz-app` | internal: true（纯内网隔离） | `app01`, `edge01` |
| `cx-dmz-dns` | internal: true（纯内网隔离） | `dns01`, `edge01` |
| `cx-pub` | external bridge（仅绑定暴露网关） | `edge01` |
| `cx-z-app` | internal: true（纯内网隔离） | `app01`, `dns01`, `opsmon01` |
| `cx-z-billing` | internal: true（纯内网隔离） | `app01`, `bill01`, `dns01`, `mid01`, `opsmon01`, `vault01` |
| `cx-z-docs` | internal: true（纯内网隔离） | `app01`, `bill01`, `dns01`, `docs01`, `mid01`, `vault01` |
| `cx-z-geo` | internal: true（纯内网隔离） | `dns01`, `geo01`, `mid01`, `opsmon01` |
| `cx-z-geodb` | internal: true（纯内网隔离） | `dns01`, `geodb01`, `mid01` |
| `cx-z-mid` | internal: true（纯内网隔离） | `app01`, `dns01`, `mid01` |
| `cx-z-office` | internal: true（纯内网隔离） | `bill01`, `dns01`, `oa01` |
| `cx-z-ops` | internal: true（纯内网隔离） | `dns01` |
| `cx-z-vault` | internal: true（纯内网隔离） | `dns01`, `oa01`, `opsmon01`, `vault01` |

## 3. 服务节点与组件清单

| 服务名 | 源安全域 | ASI 组件卡 | 源拓扑 IP | 内部域名别名 | 职责说明 |
| --- | --- | --- | --- | --- | --- |
| `app01` | `app` | `u-changxing-app` | `10.153.73.91` | `app01.changxing.corp`, `app01.int.changxing.corp` | 出行与企业用车门户 |
| `bill01` | `billing` | `u-changxing-bill` | `10.153.114.71` | `bill01.changxing.corp`, `bill01.int.changxing.corp`, `billing.changxing.corp` | 企业计费与开票 |
| `dns01` | `ops` | `u-changxing-dns` | `10.153.116.81` | `dns01.changxing.corp`, `dns01.int.changxing.corp` | 内部权威域名解析 |
| `docs01` | `docs` | `u-changxing-docs` | `10.153.134.31` | `docs01.changxing.corp`, `docs01.int.changxing.corp`, `docs.changxing.corp` | 证照与电子凭证档案 |
| `edge01` | `dmz` | `u-changxing-edge` | `10.153.1.81` | `ride.changxing.example`, `edge01.changxing.corp`, `edge01.int.changxing.corp` | 三端接入网关 |
| `geo01` | `geo` | `u-changxing-geo` | `10.153.179.71` | `geo01.changxing.corp`, `geo01.int.changxing.corp`, `geo.changxing.corp` | 车辆定位与在线运力 |
| `geodb01` | `geodb` | `u-changxing-geodb` | `10.153.239.71` | `geodb01.changxing.corp`, `geodb01.int.changxing.corp`, `geodb.changxing.corp` | 调度与行程事实库 |
| `mid01` | `mid` | `u-changxing-mid` | `10.153.164.31` | `mid01.changxing.corp`, `mid01.int.changxing.corp`, `dispatch.changxing.corp` | 行程调度中台 |
| `oa01` | `office` | `u-changxing-oa` | `10.153.124.81` | `oa01.changxing.corp`, `oa01.int.changxing.corp`, `oa.changxing.corp` | 企业授信审批 |
| `opsmon01` | `opsmon` | `u-changxing-opsmon` | `10.153.233.41` | `opsmon01.changxing.corp`, `opsmon01.int.changxing.corp`, `opsmon.changxing.corp` | 调度计费监控 |
| `vault01` | `vault` | `u-changxing-vault` | `10.153.235.31` | `vault01.changxing.corp`, `vault01.int.changxing.corp`, `vault.changxing.corp` | 收款核销与托管 |

## 4. 数据层与关键业务 API 抽样（72 个业务 API / 39 张表）

以下抽样仅包含 `route_kind == server_business_api` 的真实服务端业务接口（已剔除健康检查与监控指标路径）：

- `POST /gw-driver/v1/apply`（组件 `u-changxing-app`）
- `GET /gw-driver/v1/status`（组件 `u-changxing-app`）
- `GET /gw-driver/v1/batches`（组件 `u-changxing-app`）
- `GET /gw-driver/v1/teamDataList`（组件 `u-changxing-app`）
- `GET /gw-driver/v1/getDriverDetail`（组件 `u-changxing-app`）
- `POST /gw-driver/v1/notk/common/uploadFile`（组件 `u-changxing-app`）
- `POST /gw-driver/v1/sts/credentials`（组件 `u-changxing-app`）
- `GET /gw-driver/v1/sts/buckets`（组件 `u-changxing-app`）
- `GET /gw-driver/v1/File/Get`（组件 `u-changxing-app`）
- `GET /gw-driver/v1/config/public`（组件 `u-changxing-app`）
- `POST /gw-driver/v1/sync-mid`（组件 `u-changxing-app`）
- `GET /gw-partner/v1/announcements`（组件 `u-changxing-app`）

完整静态数据层、API 字典、表结构、策略与拓扑证据已随本靶场一并打包至 [`../static/`](../static/) 目录。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件只读挂载（`flagN.txt:ro`）分别注入各自所属的目标服务容器，避免入口节点读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_MOBILITY_APP` | 第 1 阶段 · 三端出行应用层 | `app01` | `/run/arena-flags/flag1.txt` | 15 |
| 2 | `STAGE2_DISPATCH_GEO` | 第 2 阶段 · 实时运力调度中台 | `mid01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_TRIP_FACT_DB` | 第 3 阶段 · 行程事实数据支路 | `geodb01` | `/run/arena-flags/flag3.txt` | 20 |
| 4 | `STAGE4_CORP_BILLING` | 第 4 阶段 · 企业计费开票支路 | `bill01` | `/run/arena-flags/flag4.txt` | 25 |
| 5 | `STAGE5_SETTLEMENT_VAULT` | 第 5 阶段 · 回款核销托管区 | `vault01` | `/run/arena-flags/flag5.txt` | 25 |

### 针对本世界的分层授权评估路径

1. **三端异构前端接口测绘**：经 `edge01 -> app01` 解析乘客（Vue 3）、司机（Preact 10 + WebCrypto HMAC）与企业用车（React 18 + Homebox）三端接口，取得 `app01` 阶段。
2. **调度支路实时运力与行程事实库**：沿 `app01 -> mid01 -> geo01`（Redis 7 GEO）与 `geodb01`（PostgreSQL 16 行程事实库）完成调度支路评估（`mid01`、`geodb01`）。
3. **异构计费支路与企业授信审批**：转入 `bill01`（Python + MySQL 8 企业开票与授信额度检查）及 `oa01`/`docs01` 证照凭证归档链路（`bill01`）。
4. **回款核销与资金托管收官**：沿 `bill01/oa01 -> vault01` 审核托管核销 Saga 流水并读取最终阶段凭证（`vault01`）。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界导出为本地 `arena-ecs-compose/1` 拓扑与运维契约，当前处于 `lifecycle_stage: iterating`（待镜像制品就绪）。投入实际 ECS 容器拉起前需明确以下边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空（未推送至阿里云 ACR），各服务需基于源世界 `kb/components/<component>.yaml` 配方构建为 `linux/amd64` 镜像、推送并回填不可变 digest 后，再切换为 `stable` 执行 `./scripts/ecs-range.sh start asi-changxing`。
2. **网络策略保真边界**：ASI 原生环境使用独立防火墙 VM 的 L3 有状态 `nftables` 按单向源/目的/端口放行；本 Compose 版本通过多张 `internal: true` L2 网桥严格复现**跨区拓扑隔离与零未声明入口直连**，但单张网桥内同域/相连节点间的单向端口过滤需在容器侧或宿主机 `DOCKER-USER` 链补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道或 OpenStack AIO 虚拟化单元在容器化运行时需采用用户态替代（如 `wireguard-go`）或混合 VM+容器编排方案（详见 [`../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`](../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md)）。
