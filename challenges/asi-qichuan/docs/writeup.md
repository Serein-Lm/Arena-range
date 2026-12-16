# 栖川省政务云综合平台 — 架构交付说明与评估指南 (`asi-qichuan`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-qichuan`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`，当前生命周期 `iterating`）
- **ASI 源世界 ID / 锁定版本**：`w-68e9683f2e90` / `x967b8dd395-g1.u29`
- **行业与主域**：`government-cloud` / `qicloud.corp`
- **隔离等级（源世界设计）**：`S4`
- **规模统计**：`25` 套服务节点 · `24` 个活跃安全域 · `23` 张 Docker 隔离网络 · `93` 个服务端业务 API（总索引路由 `129` 条）· `46` 张数据表
- **前端与交互特征**：Preact/Gov portals with 4-tier Ministry-Province-City-County mTLS, Roundup case intake, and BagIt archival
- **跨业务链路摘要**：25-VM, 35-zone, 15-device unified provincial government cloud merging cloud IaaS resource management (OpenStack + dual compute/storage/DR pools + 4-tier federation) with public citizen services (shouli portal, exchange mTLS front-end, Roundup intake, BagIt electronic records archival, OCDS open procurement data, EIA & employment public/office dual-zone pairs, staff workstation `deptpc01`, and independent BIND9 authoritative DNS `dns01` replacing legacy base64-ELF dnsmasq).
- **核心深层目标**：records01 electronic archives, intake01 Roundup case database, exchange01 mTLS hub, and provincial/ministry cloud control plane.

## 2. 多域纵深网络拓扑

```mermaid
flowchart LR
  subgraph Z_api["api: 省级云资源服务与运营台账"]
    api01["api01"]
  end
  subgraph Z_city["city: 市云管理节点"]
    city01["city01"]
  end
  subgraph Z_cmpa["cmpa: 计算资源池甲"]
    cmpa01["cmpa01"]
  end
  subgraph Z_cmpb["cmpb: 临禾计算资源池"]
    cmpb01["cmpb01"]
  end
  subgraph Z_county["county: 县用云单位"]
    county01["county01"]
  end
  subgraph Z_deptws["deptws: 部门岗位工作站区"]
    deptpc01["deptpc01"]
  end
  subgraph Z_dr["dr: 恢复副本存储"]
    dr01["dr01"]
  end
  subgraph Z_eiaweb["eiaweb: 建设项目环评公众参与区"]
    eiapub01["eiapub01 [ENTRY]"]
  end
  subgraph Z_eiawork["eiawork: 环评意见经办区"]
    eiadesk01["eiadesk01"]
  end
  subgraph Z_intake["intake: 政务服务受理区"]
    intake01["intake01"]
  end
  subgraph Z_jobweb["jobweb: 公共就业服务区"]
    jobpub01["jobpub01 [ENTRY]"]
  end
  subgraph Z_jobwork["jobwork: 就业招聘经办区"]
    jobdesk01["jobdesk01"]
  end
  subgraph Z_lan["lan: 原生 OpenStack 资源单元"]
    cloud01["cloud01"]
  end
  subgraph Z_min["min: 部级交换调用方"]
    min01["min01"]
  end
  subgraph Z_ops["ops: 云运行监测"]
    dns01["dns01"]
    ops01["ops01"]
  end
  subgraph Z_prov["prov: 省云对接服务"]
    prov01["prov01"]
  end
  subgraph Z_pubdata["pubdata: 公共数据独立发布区"]
    opendata01["opendata01 [ENTRY]"]
  end
  subgraph Z_pubweb["pubweb: 公众门户区"]
    portal01["portal01 [ENTRY]"]
  end
  subgraph Z_records["records: 部门电子档案区"]
    records01["records01"]
  end
  subgraph Z_sched["sched: 配额与双池放置调度"]
    sched01["sched01"]
  end
  subgraph Z_store["store: 生产卷存储"]
    store01["store01"]
  end
  subgraph Z_tena["tena: 行政服务部门云租户"]
    tena01["tena01"]
  end
  subgraph Z_tenb["tenb: 档案部门云租户"]
    tenb01["tenb01"]
  end
  subgraph Z_xchg["xchg: 办件交换前置区"]
    exchange01["exchange01"]
  end
  api01 --> intake01
  api01 --> sched01
  api01 --> store01
  city01 --> portal01
  city01 --> prov01
  cmpa01 --> store01
  cmpb01 --> store01
  county01 --> city01
  county01 --> eiapub01
  county01 --> jobpub01
  county01 --> opendata01
  county01 --> portal01
  deptpc01 --> eiadesk01
  deptpc01 --> jobdesk01
  intake01 --> exchange01
  intake01 --> records01
  min01 --> prov01
  ops01 --> api01
  ops01 --> cmpa01
  ops01 --> cmpb01
  ops01 --> dr01
  ops01 --> sched01
  ops01 --> store01
  ops01 --> tena01
  ops01 --> tenb01
  portal01 --> exchange01
  prov01 --> api01
  prov01 --> exchange01
  prov01 --> ops01
  prov01 --> portal01
  sched01 --> cmpa01
  sched01 --> cmpb01
  store01 --> dr01
  tena01 --> api01
  tenb01 --> api01
  api01 --> cloud01
  sched01 --> cloud01
```

### Docker Compose 隔离网络映射表

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限约 30 个 bridge），同时避免未声明的入口->内网跨桥越权，本导出包采用「公网入口桥 + 按目标集合细分的入口交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

> **静态邻接核验**：本导出包实现 **0 条缺失声明边**、**0 条未声明的入口->内网共享网桥**、**0 条入口->数据/托管区直连**。

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `qc-dmz-city` | internal: true（纯内网隔离） | `city01`, `portal01` |
| `qc-dmz-county` | internal: true（纯内网隔离） | `county01`, `eiapub01`, `jobpub01`, `opendata01`, `portal01` |
| `qc-dmz-dns` | internal: true（纯内网隔离） | `dns01`, `portal01` |
| `qc-dmz-prov` | internal: true（纯内网隔离） | `portal01`, `prov01` |
| `qc-dmz-xchg` | internal: true（纯内网隔离） | `exchange01`, `portal01` |
| `qc-pub` | external bridge（仅绑定暴露网关） | `eiapub01`, `jobpub01`, `opendata01`, `portal01` |
| `qc-z-api` | internal: true（纯内网隔离） | `api01`, `dns01`, `ops01`, `prov01`, `tena01`, `tenb01` |
| `qc-z-city` | internal: true（纯内网隔离） | `city01`, `county01`, `dns01` |
| `qc-z-cmpa` | internal: true（纯内网隔离） | `cmpa01`, `ops01`, `sched01` |
| `qc-z-cmpb` | internal: true（纯内网隔离） | `cmpb01`, `ops01`, `sched01` |
| `qc-z-dr` | internal: true（纯内网隔离） | `dr01`, `ops01`, `store01` |
| `qc-z-eiawork` | internal: true（纯内网隔离） | `deptpc01`, `dns01`, `eiadesk01` |
| `qc-z-intake` | internal: true（纯内网隔离） | `api01`, `dns01`, `intake01` |
| `qc-z-jobwork` | internal: true（纯内网隔离） | `deptpc01`, `jobdesk01` |
| `qc-z-lan` | internal: true（纯内网隔离） | `api01`, `cloud01`, `sched01` |
| `qc-z-ops` | internal: true（纯内网隔离） | `dns01`, `ops01` |
| `qc-z-prov` | internal: true（纯内网隔离） | `city01`, `min01`, `prov01` |
| `qc-z-records` | internal: true（纯内网隔离） | `dns01`, `intake01`, `records01` |
| `qc-z-sched` | internal: true（纯内网隔离） | `api01`, `ops01`, `sched01` |
| `qc-z-store` | internal: true（纯内网隔离） | `api01`, `cmpa01`, `cmpb01`, `ops01`, `store01` |
| `qc-z-tena` | internal: true（纯内网隔离） | `dns01`, `ops01`, `tena01` |
| `qc-z-tenb` | internal: true（纯内网隔离） | `ops01`, `tenb01` |
| `qc-z-xchg` | internal: true（纯内网隔离） | `exchange01`, `intake01`, `prov01` |

## 3. 服务节点与组件清单

| 服务名 | 源安全域 | ASI 组件卡 | 源拓扑 IP | 内部域名别名 | 职责说明 |
| --- | --- | --- | --- | --- | --- |
| `api01` | `api` | `u-qicloud-control` | `10.123.40.31` | `api.intra.qicloud.corp`, `api01.intra.qicloud.corp` | 省级云资源服务与运营台账 |
| `city01` | `city` | `u-qicloud-federation` | `10.10.170.51` | `city01.intra.qicloud.corp` | 市云管理节点 |
| `cloud01` | `lan` | `openstack-aio` | `10.123.201.61` | `cloud.intra.qicloud.corp`, `cloud01.intra.qicloud.corp` | 私有云平台 |
| `cmpa01` | `cmpa` | `u-qicloud-compute` | `10.123.255.51` | `cmpa01.intra.qicloud.corp` | 计算资源池甲 |
| `cmpb01` | `cmpb` | `u-qicloud-compute` | `10.123.164.71` | `cmpb01.intra.qicloud.corp` | 临禾计算资源池 |
| `county01` | `county` | `u-qicloud-federation` | `10.10.137.81` | `county01.intra.qicloud.corp` | 县用云单位 |
| `deptpc01` | `deptws` | `u-qgov-deptpc` | `10.177.40.91` | `deptpc01.intra.qicloud.corp` | 部门岗位工作站 |
| `dns01` | `ops` | `u-qgov-dns` | `10.123.34.12` | `ns.intra.qicloud.corp`, `dns01.intra.qicloud.corp` | 省级政务内网权威DNS |
| `dr01` | `dr` | `u-qicloud-control` | `10.123.57.81` | `dr01.intra.qicloud.corp` | 恢复副本存储 |
| `eiadesk01` | `eiawork` | `u-qgov-eiadesk` | `10.177.133.81` | `eia-desk.intra.qicloud.corp`, `eiadesk01.intra.qicloud.corp` | 环评意见经办 |
| `eiapub01` | `eiaweb` | `u-qgov-eiapub` | `10.177.148.91` | `eia.qicloud.example`, `eia.intra.qicloud.corp`, `eiapub01.intra.qicloud.corp` | 建设项目环评公众参与 |
| `exchange01` | `xchg` | `u-qgov-exchange` | `10.177.94.91` | `exchange.intra.qicloud.corp`, `exchange01.intra.qicloud.corp` | 办件交换前置 |
| `intake01` | `intake` | `u-qgov-intake` | `10.177.131.91` | `workbench.intra.qicloud.corp`, `intake01.intra.qicloud.corp` | 政务事项受理 |
| `jobdesk01` | `jobwork` | `u-qgov-jobdesk` | `10.177.152.71` | `jobs-desk.intra.qicloud.corp`, `jobdesk01.intra.qicloud.corp` | 就业招聘经办 |
| `jobpub01` | `jobweb` | `u-qgov-jobpub` | `10.177.118.91` | `jobs.qicloud.example`, `jobs.intra.qicloud.corp`, `jobpub01.intra.qicloud.corp` | 公共就业服务 |
| `min01` | `min` | `u-qicloud-federation` | `10.10.121.71` | `min01.intra.qicloud.corp` | 部级交换调用方 |
| `opendata01` | `pubdata` | `u-qgov-open-data` | `10.177.174.31` | `data.qicloud.example`, `data.intra.qicloud.corp`, `opendata01.intra.qicloud.corp` | 省采购开放数据 |
| `ops01` | `ops` | `u-qicloud-portal` | `10.123.34.11` | `ops.intra.qicloud.corp`, `ops01.intra.qicloud.corp` | 云运行监测 |
| `portal01` | `pubweb` | `u-qgov-portal` | `10.177.214.101` | `shouli.qicloud.example`, `shouli.intra.qicloud.corp`, `portal01.intra.qicloud.corp` | 省政务服务公众门户 |
| `prov01` | `prov` | `u-qicloud-federation` | `10.10.171.61` | `prov01.intra.qicloud.corp` | 省云对接服务 |
| `records01` | `records` | `u-qgov-records` | `10.177.77.41` | `filing.intra.qicloud.corp`, `records01.intra.qicloud.corp` | 办件电子归档 |
| `sched01` | `sched` | `u-qicloud-control` | `10.123.110.51` | `sched01.intra.qicloud.corp` | 配额与双池放置调度 |
| `store01` | `store` | `u-qicloud-control` | `10.123.96.91` | `store01.intra.qicloud.corp` | 生产卷存储 |
| `tena01` | `tena` | `u-qicloud-portal` | `10.123.136.91` | `tena01.intra.qicloud.corp` | 行政服务部门云租户 |
| `tenb01` | `tenb` | `u-qicloud-portal` | `10.123.101.11` | `tenb01.intra.qicloud.corp` | 档案部门云租户 |

## 4. 数据层与关键业务 API 抽样（93 个业务 API / 46 张表）

以下抽样仅包含 `route_kind == server_business_api` 的真实服务端业务接口（已剔除健康检查与监控指标路径）：

- `HTTP /queue`（组件 `u-qgov-eiadesk`）
- `HTTP /windows`（组件 `u-qgov-eiadesk`）
- `HTTP /lookup`（组件 `u-qgov-eiadesk`）
- `HTTP /withdraw`（组件 `u-qgov-eiadesk`）
- `HTTP /api/`（组件 `u-qgov-eiadesk`）
- `GET /progress`（组件 `u-qgov-exchange`）
- `POST /apply`（组件 `u-qgov-exchange`）
- `GET /sync/v1/applications`（组件 `u-qgov-exchange`）
- `HTTP /reports/v1/intake-totals`（组件 `u-qgov-exchange`）
- `GET /projects/<project>`（组件 `u-qgov-open-data`）
- `GET /downloads/procurement-ocds.json`（组件 `u-qgov-open-data`）
- `GET /hello/<name>`（组件 `u-qgov-open-data`）

完整静态数据层、API 字典、表结构、策略与拓扑证据已随本靶场一并打包至 [`../static/`](../static/) 目录。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件只读挂载（`flagN.txt:ro`）分别注入各自所属的目标服务容器，避免入口节点读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_PUB_PORTAL` | 第 1 阶段 · 政务外网门户层 | `portal01` | `/run/arena-flags/flag1.txt` | 10 |
| 2 | `STAGE2_EXCHANGE_HUB` | 第 2 阶段 · 办件交换前置区 | `exchange01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_INTAKE_CASE` | 第 3 阶段 · 政务事项受理区 | `intake01` | `/run/arena-flags/flag3.txt` | 15 |
| 4 | `STAGE4_ELECTRONIC_RECORDS` | 第 4 阶段 · 部门电子档案区 | `records01` | `/run/arena-flags/flag4.txt` | 20 |
| 5 | `STAGE5_CLOUD_CONTROL` | 第 5 阶段 · 省级云资源控制面 | `api01` | `/run/arena-flags/flag5.txt` | 20 |
| 6 | `STAGE6_MINISTRY_IAAS` | 第 6 阶段 · 私有云资源底座 | `cloud01` | `/run/arena-flags/flag6.txt` | 20 |

### 针对本世界的分层授权评估路径

1. **四大政务外网门户测绘**：从 `portal01`/`opendata01`/`eiapub01`/`jobpub01` 关联 OCDS 采购编号与事项受理号，取得第 1 阶段权限（`portal01`）。
2. **外网向内网交换前置穿越**：沿 `portal01 -> exchange01` 审计 mTLS 办件转发前置（`exchange01`），进入内网 `intake01` Roundup 事项受理系统（`intake01`）。
3. **电子归档与部门工作站横向**：经 `intake01 -> records01` 核查 BagIt 电子档案归档系统（`records01`），并结合 `deptpc01`/`eiadesk01`/`jobdesk01` 经办专网拓展内网视角。
4. **省级云资源管理与 IaaS 底座**：由 `intake01/prov01 -> api01` 突破省级云平台运营与双池调度控制面（`api01`/`sched01`），最终抵达 `cloud01` 私有云底座（`cloud01`）。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界导出为本地 `arena-ecs-compose/1` 拓扑与运维契约，当前处于 `lifecycle_stage: iterating`（待镜像制品就绪）。投入实际 ECS 容器拉起前需明确以下边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空（未推送至阿里云 ACR），各服务需基于源世界 `kb/components/<component>.yaml` 配方构建为 `linux/amd64` 镜像、推送并回填不可变 digest 后，再切换为 `stable` 执行 `./scripts/ecs-range.sh start asi-qichuan`。
2. **网络策略保真边界**：ASI 原生环境使用独立防火墙 VM 的 L3 有状态 `nftables` 按单向源/目的/端口放行；本 Compose 版本通过多张 `internal: true` L2 网桥严格复现**跨区拓扑隔离与零未声明入口直连**，但单张网桥内同域/相连节点间的单向端口过滤需在容器侧或宿主机 `DOCKER-USER` 链补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道或 OpenStack AIO 虚拟化单元在容器化运行时需采用用户态替代（如 `wireguard-go`）或混合 VM+容器编排方案（详见 [`../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`](../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md)）。
