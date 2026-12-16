# 星驰智能汽车企业平台 — 架构交付说明与评估指南 (`asi-xingchi`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-xingchi`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`）
- **ASI 源世界 ID / 锁定版本**：`w-aa1afd0edbd3` / `x3651799df0-g1.u18`
- **行业与主域**：`smart-automotive` / `xingchiauto.corp`
- **隔离等级（源世界设计）**：`S3`
- **规模统计**：`10` 套服务节点 · `6` 个活跃安全域 · `7` 张 Docker 隔离网络 · `211` 个业务 API · `43` 张数据表
- **前端与交互特征**：Vue3/Vite + TypeScript SPA + WebCrypto BFF + enterprise SSO across 4 business domains
- **跨业务链路摘要**：10-VM / 7-Docker-stack smart automaker platform segmented across DMZ edge proxy, app proxy, identity hub, owner mall/life portal, supplier synergy (`yht01`), factory MES (`fty01`), BOSS operations, corporate OA/BPM, Gitea+Grafana+Loki observability (`obs01`), and independent BIND9 authoritative DNS (`dns01`) serving 4 enterprise zones (`xingchiauto.corp`, `xcfactory.corp`, `xingchioa.corp`, `yunshan-ai.corp`).
- **核心深层目标**：fty01 manufacturing MES tenant records, obs01 Gitea source repositories & PostgreSQL credentials, idhub01 SSO & boss01 corporate operations.

## 2. 多域纵深网络拓扑

```mermaid
flowchart LR
  subgraph Z_app["app: 应用反向代理区"]
    apppx01["apppx01"]
  end
  subgraph Z_corp["corp: 运营管理与办公合规区"]
    boss01["boss01"]
    oa01["oa01"]
  end
  subgraph Z_dmz["dmz: 边界边缘接入区"]
    edge01["edge01 [ENTRY]"]
  end
  subgraph Z_life["life: 车主生态与统一身份区"]
    idhub01["idhub01"]
    portal01["portal01"]
  end
  subgraph Z_obs["obs: 可观测性、审计与内网 DNS 区"]
    dns01["dns01"]
    obs01["obs01"]
  end
  subgraph Z_supply["supply: 供应链与制造执行区"]
    fty01["fty01"]
    yht01["yht01"]
  end
  apppx01 --> boss01
  apppx01 --> portal01
  apppx01 --> yht01
  boss01 --> oa01
  boss01 --> obs01
  edge01 --> apppx01
  oa01 --> boss01
  oa01 --> obs01
  portal01 --> idhub01
  yht01 --> fty01
```

### Docker Compose 隔离网络映射表

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限 ~30 个 bridge），同时严守 **DMZ 不得直连深层数据/托管/办公域** 的隔离不变量，本导出包采用「公网入口桥 + DMZ 单跳交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `xc-dmz-app` | internal: true（纯内网隔离） | `apppx01`, `dns01`, `edge01` |
| `xc-dmz-dns` | internal: true（纯内网隔离） | `dns01`, `edge01` |
| `xc-pub` | external bridge（仅绑定暴露网关） | `edge01` |
| `xc-z-corp` | internal: true（纯内网隔离） | `apppx01`, `boss01`, `dns01`, `oa01` |
| `xc-z-life` | internal: true（纯内网隔离） | `apppx01`, `dns01`, `idhub01`, `portal01` |
| `xc-z-obs` | internal: true（纯内网隔离） | `boss01`, `dns01`, `oa01`, `obs01` |
| `xc-z-supply` | internal: true（纯内网隔离） | `apppx01`, `dns01`, `fty01`, `yht01` |

## 3. 服务节点与组件清单

| 服务名 | 源安全域 | ASI 组件卡 | 源拓扑 IP | 内部域名别名 | 职责说明 |
| --- | --- | --- | --- | --- | --- |
| `apppx01` | `app` | `u-xcapppx` | `10.173.254.41` | `apppx01.xingchiauto.corp`, `supplier.xingchiauto.corp`, `ehs.xingchiauto.corp` | 应用反向代理 |
| `boss01` | `corp` | `u-xcboss` | `10.173.14.101` | `boss01.xingchiauto.corp`, `boss.xingchiauto.corp`, `ops.xingchiauto.corp` | 运营管理宿主 / 运营后台与缓存 |
| `dns01` | `obs` | `u-xcdns` | `10.173.33.32` | `dns01.xingchiauto.corp` | 企业内网权威DNS服务 |
| `edge01` | `dmz` | `u-xcedge` | `10.173.163.31` | `www.xingchiauto.example`, `edge01.xingchiauto.corp`, `www.xingchiauto.corp` | 统一边缘入口 |
| `fty01` | `supply` | `u-xcfty` | `10.173.20.41` | `fty01.xingchiauto.corp`, `mes.xcfactory.corp`, `fty01.xcfactory.corp` | 制造执行宿主 / 工厂智造与供应链库 |
| `idhub01` | `life` | `u-xcidhub` | `10.173.57.51` | `idhub01.xingchiauto.corp`, `id.xingchiauto.corp` | 统一身份宿主 / 统一身份与账户库 |
| `oa01` | `corp` | `u-xcoa` | `10.173.14.102` | `oa01.xingchiauto.corp`, `oa.xingchiauto.corp`, `oa.xingchioa.corp` | 办公合规宿主 / 安全培训、审批与合同管理 |
| `obs01` | `obs` | `u-xcobs` | `10.173.33.31` | `obs01.xingchiauto.corp`, `obs.xingchiauto.corp`, `git.yunshan-ai.corp` | 可观测性宿主 / 监控、日志与代码托管 |
| `portal01` | `life` | `u-xcportal` | `10.173.57.52` | `portal01.xingchiauto.corp`, `mall.xingchiauto.corp`, `life.xingchiauto.corp` | 车主门户宿主 / 车主社区、商城与试驾 |
| `yht01` | `supply` | `u-xcyht` | `10.173.20.42` | `yht01.xingchiauto.corp`, `yht.xingchiauto.corp`, `supply.xingchiauto.corp` | 供应商协同宿主 / 友互通供应商工作台 |

## 4. 数据层与关键业务 API 抽样（共 211 个 API / 43 张表）

- `GET /icn-oas-api/v1/os/sts/read`（组件 `u-xcboss`）
- `GET /icn-oas-api/v1/os/sts/write`（组件 `u-xcboss`）
- `GET /fed-appmonitor-service/api/ois/getPermission`（组件 `u-xcboss`）
- `GET /bos/<bucket>/<path:key>`（组件 `u-xcboss`）
- `PUT /bos/<bucket>/<path:key>`（组件 `u-xcboss`）
- `HEAD /bos/<bucket>/<path:key>`（组件 `u-xcboss`）
- `POST /bos/<bucket>/<path:key>`（组件 `u-xcboss`）
- `DELETE /bos/<bucket>/<path:key>`（组件 `u-xcboss`）
- `GET /xcops-service-ois-app/ois/file/service/urls`（组件 `u-xcboss`）
- `GET /xcops-service-ois-app/ois/file/service/url`（组件 `u-xcboss`）
- `POST /mall-admin-api/v1-0/upload/file`（组件 `u-xcboss`）
- `GET /mall-admin-api/v1-0/resources/enums`（组件 `u-xcboss`）

完整数据层、API 字典、表结构与跨业务证据请查阅 `/root/rgraph-go/range-docs/worlds/xingchi/`。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件挂载（`flagN.txt:ro`）分别注入至各自所属的目标服务容器，避免 DMZ 节点越权读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_EDGE_PORTAL` | 第 1 阶段 · 车主生态门户与代理突破 | `portal01` | `/run/arena-flags/flag1.txt` | 15 |
| 2 | `STAGE2_IDHUB_SSO` | 第 2 阶段 · 统一身份中心与账户体系 | `idhub01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_SUPPLY_MES` | 第 3 阶段 · 供应商协同与工厂智造 MES | `fty01` | `/run/arena-flags/flag3.txt` | 20 |
| 4 | `STAGE4_BOSS_OA` | 第 4 阶段 · 集团运营中台与办公合规区 | `oa01` | `/run/arena-flags/flag4.txt` | 25 |
| 5 | `STAGE5_OBS_GITEA` | 第 5 阶段 · 可观测性中心与内部源码仓库 | `obs01` | `/run/arena-flags/flag5.txt` | 25 |

### 建议授权评估顺序

1. **外围入口与前端逆向**：通过对外暴露端口访问入口服务，解析前端 SPA/静态资源与 API 参数契约，确认跨业务统一标识。
2. **身份认证与中台横向**：结合第一阶段获取的业务上下文或凭据，审计认证/中台/代理层的越权、签名或转发逻辑，穿越 DMZ 交接桥进入业务应用区。
3. **内网发现与域间隔离突破**：借助容器内 DNS 别名与配置文件发现内部办公、审批、监控或调度支路，逐跳获取高权限凭据。
4. **核心账本/档案/托管层收官**：抵达最深层的数据库、对象存证或资金托管容器，读取最终阶段 Flag 并核验数据完整性。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界严格导出为本地 `arena-ecs-compose/1` 拓扑与运维契约。投入实际 ECS 容器拉起前，需明确以下架构边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空，表示各服务的容器镜像需基于源世界 `kb/components/<component>.yaml` 中的软件栈与初始化逻辑构建为对应 `linux/amd64` 镜像并推送至 `${ARENA_ACR_PREFIX}/asi-xingchi/<service>:x3651799df0-g1.u18` 后，方可执行 `./scripts/ecs-range.sh start asi-xingchi`。
2. **网络策略保真边界**：ASI 原生环境使用独立路由器/防火墙 VM 的 L3 有状态 `nftables` 按端口单向放行；本 Compose 版本通过多张 `internal: true` L2 网桥复现**域间拓扑隔离与零 DMZ->深层直连**，但单张网桥内同域节点间的细粒度单向端口限制需结合容器侧 iptables/应用鉴权或宿主机防火墙规则补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道、或 OpenStack AIO 虚拟化节点（如适用）在容器化运行时需采用专用进程守护/用户态替代或混合 VM+容器编排方案（详见 `/root/rgraph-go/docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`）。
