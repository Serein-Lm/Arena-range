# 山雀生活社区平台 — 架构交付说明与评估指南 (`asi-shanque`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-shanque`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`，当前生命周期 `iterating`）
- **ASI 源世界 ID / 锁定版本**：`w-1671bf4da53e` / `x6ea6820ed2-g2.u12`
- **行业与主域**：`lifestyle-community` / `shanque.corp`
- **隔离等级（源世界设计）**：`S4`
- **规模统计**：`14` 套服务节点 · `12` 个活跃安全域 · `12` 张 Docker 隔离网络 · `34` 个服务端业务 API（总索引路由 `81` 条）· `26` 张数据表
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

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限约 30 个 bridge），同时避免未声明的入口->内网跨桥越权，本导出包采用「公网入口桥 + 按目标集合细分的入口交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

> **源拓扑显式业务直连说明**：以下入口与存储/数据节点的共享网桥均来自源 ASI 拓扑的显式业务依赖（非意外网桥泄露）：`ads01 -> pg01`、`shop01 -> pg01`；此外所有未声明的入口->内网跨区邻接均为 **0**。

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

## 4. 数据层与关键业务 API 抽样（34 个业务 API / 26 张表）

以下抽样仅包含 `route_kind == server_business_api` 的真实服务端业务接口（已剔除健康检查与监控指标路径）：

- `HTTP /api/session`（组件 `east01`）
- `HTTP /api/logout`（组件 `east01`）
- `POST /api/creators`（组件 `east01`）
- `HTTP /api/drafts`（组件 `east01`）
- `HTTP /api/media`（组件 `east01`）
- `HTTP /api/`（组件 `east01`）
- `GET /api/products`（组件 `shop01`）
- `GET /api/products/{id}`（组件 `shop01`）
- `POST /api/merchant/products`（组件 `shop01`）
- `POST /api/orders`（组件 `shop01`）
- `GET /api/orders/{id}`（组件 `shop01`）
- `GET /api/merchant/orders`（组件 `shop01`）

完整静态数据层、API 字典、表结构、策略与拓扑证据已随本靶场一并打包至 [`../static/`](../static/) 目录。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件只读挂载（`flagN.txt:ro`）分别注入各自所属的目标服务容器，避免入口节点读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_COMMUNITY_EDGE` | 第 1 阶段 · 社区内容主站层 | `east01` | `/run/arena-flags/flag1.txt` | 15 |
| 2 | `STAGE2_SHOP_ESCROW` | 第 2 阶段 · 市集担保交易层 | `shop01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_OFFICE_REVIEW` | 第 3 阶段 · 办公审核协作区 | `review01` | `/run/arena-flags/flag3.txt` | 20 |
| 4 | `STAGE4_PRIVATE_TUNNEL` | 第 4 阶段 · 私有云核心协作区 | `core01` | `/run/arena-flags/flag4.txt` | 25 |
| 5 | `STAGE5_COMMERCIAL_PG` | 第 5 阶段 · 商业交易数据专网 | `pg01` | `/run/arena-flags/flag5.txt` | 25 |

### 针对本世界的分层授权评估路径

1. **三入口内容/市集/投放联动**：从 `edge01 -> east01/west01` 的实时检索与内容站入手（`east01`），并交叉分析 `shop01` 担保钱包账本与 `ads01` 库存联动投放接口（`shop01`）。
2. **跨城办公审核面横向**：结合内容审核工单与 split-horizon DNS，定位 `review01`/`edit01`/`partner01` 办公接入席权限边界（`review01`）。
3. **公私云加密隧道穿越**：经 `east01 -> vpneast01 <-> tunnel01 -> core01` 混合云通道突破自建私有云核心协作节点（`core01`）。
4. **商业权威数据库核验**：沿 `shop01/ads01 -> pg01`（PostgreSQL `verify-full` TLS 商业专网，属源拓扑显式业务直连）核验复式钱包账本并完成最终阶段（`pg01`）。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界导出为本地 `arena-ecs-compose/1` 拓扑与运维契约，当前处于 `lifecycle_stage: iterating`（待镜像制品就绪）。投入实际 ECS 容器拉起前需明确以下边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空（未推送至阿里云 ACR），各服务需基于源世界 `kb/components/<component>.yaml` 配方构建为 `linux/amd64` 镜像、推送并回填不可变 digest 后，再切换为 `stable` 执行 `./scripts/ecs-range.sh start asi-shanque`。
2. **网络策略保真边界**：ASI 原生环境使用独立防火墙 VM 的 L3 有状态 `nftables` 按单向源/目的/端口放行；本 Compose 版本通过多张 `internal: true` L2 网桥严格复现**跨区拓扑隔离与零未声明入口直连**，但单张网桥内同域/相连节点间的单向端口过滤需在容器侧或宿主机 `DOCKER-USER` 链补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道或 OpenStack AIO 虚拟化单元在容器化运行时需采用用户态替代（如 `wireguard-go`）或混合 VM+容器编排方案（详见 [`../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`](../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md)）。
