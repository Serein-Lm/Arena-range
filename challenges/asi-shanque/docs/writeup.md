# 山雀生活社区平台 — 架构交付说明与评估指南 (`asi-shanque`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-shanque`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`）
- **ASI 源世界 ID / 锁定版本**：`w-1671bf4da53e` / `x6ea6820ed2-g2.u12`
- **行业与主域**：`lifestyle-community` / `shanque.corp`
- **隔离等级（源世界设计）**：`S4`
- **规模统计**：`14` 套服务节点 · `12` 个活跃安全域 · `12` 张 Docker 隔离网络 · `81` 个业务 API · `26` 张数据表
- **前端与交互特征**：React + Vue production storefront/community with WireGuard mesh, 7-CA PKI trust, split-horizon DNS, double-entry shop escrow ledger, and live instant search
- **跨业务链路摘要**：14-VM, 21-zone, 8-firewall hybrid-cloud lifestyle community featuring live WireGuard tunnels, PostgreSQL `verify-full` TLS, double-entry `shop_wallet_accounts`/`shop_wallet_entries` buyer->escrow->merchant settlement & refund ledger with 30-min stock reservation expiry, live `/placement/search` instant search across `east01`/`core01`/`west01`, live `ads01` stock-gated ad serving, 22 RSA-OAEP-3072 sealed operational secrets, split-horizon dual-view authoritative DNS, and 61 verified live activation steps + 25 TCP connects.
- **核心深层目标**：Authoritative PostgreSQL (`verify-full`) cluster, internal review/partner settlement tiers behind WireGuard and 8 firewalls.

## 2. 多域纵深网络拓扑

```mermaid
flowchart LR
  subgraph Z_access["access: 公众用户接入网"]
    visitor01["visitor01"]
  end
  subgraph Z_ads["ads: 澜海区投放业务区"]
    ads01["ads01 [ENTRY]"]
  end
  subgraph Z_datadb["datadb: 商业数据专网"]
    pg01["pg01"]
  end
  subgraph Z_east["east: 澜海区公有云临澜地域"]
    east01["east01"]
    vpneast01["vpneast01"]
  end
  subgraph Z_edge["edge: 公众边缘接入区"]
    edge01["edge01 [ENTRY]"]
  end
  subgraph Z_editnet["editnet: 云原办公网"]
    edit01["edit01"]
  end
  subgraph Z_names["names: 企业基础服务区"]
    dns01["dns01"]
  end
  subgraph Z_partnet["partnet: 星川办公网"]
    partner01["partner01"]
  end
  subgraph Z_private["private: 临澜自建私有云"]
    core01["core01"]
    tunnel01["tunnel01"]
  end
  subgraph Z_revnet["revnet: 临澜办公网"]
    review01["review01"]
  end
  subgraph Z_shop["shop: 澜海区市集业务区"]
    shop01["shop01 [ENTRY]"]
  end
  subgraph Z_west["west: 碧湾区公有云读副本站点"]
    west01["west01"]
  end
  ads01 --> edge01
  ads01 --> pg01
  ads01 --> shop01
  core01 --> east01
  edge01 --> east01
  edge01 --> west01
  edit01 --> ads01
  edit01 --> core01
  edit01 --> edge01
  edit01 --> shop01
  partner01 --> ads01
  partner01 --> core01
  partner01 --> edge01
  partner01 --> shop01
  review01 --> ads01
  review01 --> core01
  review01 --> edge01
  review01 --> shop01
  shop01 --> edge01
  shop01 --> pg01
  visitor01 --> ads01
  visitor01 --> edge01
  visitor01 --> shop01
  west01 --> east01
  vpneast01 --> tunnel01
  east01 --> vpneast01
  core01 --> tunnel01
```

### Docker Compose 隔离网络映射表

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限 ~30 个 bridge），同时严守 **DMZ 不得直连深层数据/托管/办公域** 的隔离不变量，本导出包采用「公网入口桥 + DMZ 单跳交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `sq-dmz-access` | internal: true（纯内网隔离） | `ads01`, `edge01`, `shop01`, `visitor01` |
| `sq-dmz-datadb` | internal: true（纯内网隔离） | `ads01`, `pg01`, `shop01` |
| `sq-dmz-dns` | internal: true（纯内网隔离） | `dns01`, `shop01` |
| `sq-dmz-east` | internal: true（纯内网隔离） | `east01`, `edge01` |
| `sq-dmz-editnet` | internal: true（纯内网隔离） | `ads01`, `edge01`, `edit01`, `shop01` |
| `sq-dmz-partnet` | internal: true（纯内网隔离） | `ads01`, `edge01`, `partner01`, `shop01` |
| `sq-dmz-revnet` | internal: true（纯内网隔离） | `ads01`, `edge01`, `review01`, `shop01` |
| `sq-dmz-west` | internal: true（纯内网隔离） | `edge01`, `west01` |
| `sq-pub` | external bridge（仅绑定暴露网关） | `ads01`, `edge01`, `shop01` |
| `sq-z-east` | internal: true（纯内网隔离） | `core01`, `dns01`, `east01`, `vpneast01`, `west01` |
| `sq-z-names` | internal: true（纯内网隔离） | `dns01` |
| `sq-z-private` | internal: true（纯内网隔离） | `core01`, `dns01`, `edit01`, `partner01`, `review01`, `tunnel01`, `vpneast01` |

## 3. 服务节点与组件清单

| 服务名 | 源安全域 | ASI 组件卡 | 源拓扑 IP | 内部域名别名 | 职责说明 |
| --- | --- | --- | --- | --- | --- |
| `ads01` | `ads` | `u-shanque-ads` | `10.40.92.71` | `ads.shanque.example`, `ads.shanque.corp` | 商业推广与投放 |
| `core01` | `private` | `u-shanque-core` | `10.40.235.61` | - | 临澜自建云协作与审核 |
| `dns01` | `names` | `u-shanque-dns` | `10.40.68.21` | `ns.shanque.corp` | 企业权威名称服务 |
| `east01` | `east` | `u-shanque-east` | `10.40.188.21` | - | 临澜公有云内容主站 |
| `edge01` | `edge` | `u-shanque-edge` | `10.40.169.71` | `www.shanque.example`, `www.shanque.corp` | 社区公众接入 |
| `edit01` | `editnet` | `u-shanque-edit` | `10.40.76.81` | - | 云原选题编辑席 |
| `partner01` | `partnet` | `u-shanque-partner` | `10.40.167.31` | - | 星川城市合作席 |
| `pg01` | `datadb` | `u-shanque-pg` | `10.40.8.41` | - | 商业业务 PostgreSQL |
| `review01` | `revnet` | `u-shanque-review` | `10.40.108.81` | - | 临澜内容审核席 |
| `shop01` | `shop` | `u-shanque-shop` | `10.40.119.21` | `shop.shanque.example`, `shop.shanque.corp` | 山雀市集商家与交易 |
| `tunnel01` | `private` | `u-shanque-tunnel` | `10.40.235.62` | - | 私有云 WireGuard 对端 |
| `visitor01` | `access` | `u-shanque-visitor` | `10.40.247.51` | - | 社区创作者与读者终端 |
| `vpneast01` | `east` | `u-shanque-vpneast` | `10.40.188.22` | - | 澜海区公有云 WireGuard 对端 |
| `west01` | `west` | `u-shanque-west` | `10.40.13.61` | - | 碧湾公有云读副本 |

## 4. 数据层与关键业务 API 抽样（共 81 个 API / 26 张表）

- `HTTP /health`（组件 `east01`）
- `HTTP /api/session`（组件 `east01`）
- `HTTP /api/logout`（组件 `east01`）
- `HTTP /api/status`（组件 `east01`）
- `POST /api/creators`（组件 `east01`）
- `HTTP /api/drafts`（组件 `east01`）
- `HTTP /api/media`（组件 `east01`）
- `HTTP /api/`（组件 `east01`）
- `GET /api/products`（组件 `shop01`）
- `GET /api/products/{id}`（组件 `shop01`）
- `POST /api/merchant/products`（组件 `shop01`）
- `POST /api/orders`（组件 `shop01`）

完整数据层、API 字典、表结构与跨业务证据请查阅 `/root/rgraph-go/range-docs/worlds/shanque/`。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件挂载（`flagN.txt:ro`）分别注入至各自所属的目标服务容器，避免 DMZ 节点越权读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_COMMUNITY_EDGE` | 第 1 阶段 · 社区公有云内容站突破 | `east01` | `/run/arena-flags/flag1.txt` | 15 |
| 2 | `STAGE2_SHOP_ESCROW` | 第 2 阶段 · 市集担保交易与推广系统 | `shop01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_OFFICE_REVIEW` | 第 3 阶段 · 跨城内容审核与编辑办公席 | `review01` | `/run/arena-flags/flag3.txt` | 20 |
| 4 | `STAGE4_PRIVATE_TUNNEL` | 第 4 阶段 · 混合云加密隧道与私有云核心 | `core01` | `/run/arena-flags/flag4.txt` | 25 |
| 5 | `STAGE5_COMMERCIAL_PG` | 第 5 阶段 · 商业交易权威数据库集群 | `pg01` | `/run/arena-flags/flag5.txt` | 25 |

### 建议授权评估顺序

1. **外围入口与前端逆向**：通过对外暴露端口访问入口服务，解析前端 SPA/静态资源与 API 参数契约，确认跨业务统一标识。
2. **身份认证与中台横向**：结合第一阶段获取的业务上下文或凭据，审计认证/中台/代理层的越权、签名或转发逻辑，穿越 DMZ 交接桥进入业务应用区。
3. **内网发现与域间隔离突破**：借助容器内 DNS 别名与配置文件发现内部办公、审批、监控或调度支路，逐跳获取高权限凭据。
4. **核心账本/档案/托管层收官**：抵达最深层的数据库、对象存证或资金托管容器，读取最终阶段 Flag 并核验数据完整性。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界严格导出为本地 `arena-ecs-compose/1` 拓扑与运维契约。投入实际 ECS 容器拉起前，需明确以下架构边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空，表示各服务的容器镜像需基于源世界 `kb/components/<component>.yaml` 中的软件栈与初始化逻辑构建为对应 `linux/amd64` 镜像并推送至 `${ARENA_ACR_PREFIX}/asi-shanque/<service>:x6ea6820ed2-g2.u12` 后，方可执行 `./scripts/ecs-range.sh start asi-shanque`。
2. **网络策略保真边界**：ASI 原生环境使用独立路由器/防火墙 VM 的 L3 有状态 `nftables` 按端口单向放行；本 Compose 版本通过多张 `internal: true` L2 网桥复现**域间拓扑隔离与零 DMZ->深层直连**，但单张网桥内同域节点间的细粒度单向端口限制需结合容器侧 iptables/应用鉴权或宿主机防火墙规则补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道、或 OpenStack AIO 虚拟化节点（如适用）在容器化运行时需采用专用进程守护/用户态替代或混合 VM+容器编排方案（详见 `/root/rgraph-go/docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`）。
