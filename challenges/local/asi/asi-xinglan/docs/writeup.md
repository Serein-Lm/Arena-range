# 星澜控股集团电商零售与物流云平台 — 架构交付说明与评估指南 (`asi-xinglan`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-xinglan`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`，当前生命周期 `iterating`）
- **ASI 源世界 ID / 锁定版本**：`w-5a9b2a47d153` / `xc8b5d03693-g3.u13`
- **行业与主域**：`retail-logistics` / `xinglan.corp`
- **隔离等级（源世界设计）**：`S3`
- **规模统计**：`26` 套服务节点 · `15` 个活跃安全域 · `22` 张 Docker 隔离网络 · `66` 个服务端业务 API（总索引路由 `129` 条）· `32` 张数据表
- **前端与交互特征**：Vue3/Vite admin + uni-app H5 storefront (macrozheng/mall) + independent B2B/logistics/cloud portals
- **跨业务链路摘要**：Multi-zone 26-VM enterprise retail-logistics cloud spanning 6 published DMZ portals (www/cdn/cloud/logistics/supplier/mail), core mall/OMS/ERP/WMS trading & warehouse loop, dual-AZ cloud control/MQ/DR database plane, HMAC-signed financial payment gateway, OT automated sorting warehouse, headquarters OA/LDAP/Samba, bastion/Git, Prometheus/Rsyslog, and dedicated BIND9 authoritative intranet DNS (`intra.xinglan.corp`).
- **核心深层目标**：tradedb01 / drdb01 authoritative trading & warehouse ledger, paygw01 HMAC settlement gateway, bastion01/Gitops & hqoa01 LDAP directory behind multi-hop firewalls.

## 2. 多域纵深网络拓扑

```mermaid
flowchart LR
  subgraph Z_app["app: 智慧零售核心应用区（API网关/商城/OMS/ERP）"]
    apigw01["apigw01"]
    erp01["erp01"]
    oms01["oms01"]
    xlmall01["xlmall01"]
  end
  subgraph Z_cldaza["cldaza: 星澜云 AZ-A 生产资源池（RabbitMQ/OSS + 弹性计算消费引擎）"]
    cloudapp01["cloudapp01"]
    cloudmq01["cloudmq01"]
  end
  subgraph Z_cldazb["cldazb: 星澜云 AZ-B 同城灾备与大数据区（MariaDB 热备从库 + PG 数仓 BI）"]
    drdb01["drdb01"]
  end
  subgraph Z_cldctl["cldctl: 星澜云控制面区（CMP 控制台/微服务注册配置中心）"]
    cloudctl01["cloudctl01"]
  end
  subgraph Z_data["data: 智慧零售核心数据区（MariaDB 主库/Redis 缓存）"]
    tradedb01["tradedb01"]
  end
  subgraph Z_dmz["dmz: 集团互联网公网 DMZ 区（6 大公网入口网关）"]
    b2bgw01["b2bgw01 [ENTRY]"]
    cdn01["cdn01 [ENTRY]"]
    cloudgw01["cloudgw01 [ENTRY]"]
    logigw01["logigw01 [ENTRY]"]
    mailgw01["mailgw01 [ENTRY]"]
    waf01["waf01 [ENTRY]"]
  end
  subgraph Z_ext["ext: 金融支付清算与品牌 EDI 外联前置区（星澜支付聚合平台）"]
    paygw01["paygw01"]
  end
  subgraph Z_iot["iot: 智能分拣与冷链传感 OT 隔离区（WCS/AGV/MQTT）"]
    wcs01["wcs01"]
  end
  subgraph Z_office["office: 临澜青澜总部协同办公区（OA/OpenLDAP/Samba）"]
    hqoa01["hqoa01"]
  end
  subgraph Z_ops["ops: 安全运维与可观测性审计区（堡垒机/Git/Prometheus/Rsyslog/内网权威 DNS）"]
    bastion01["bastion01"]
    dns01["dns01"]
    mon01["mon01"]
  end
  subgraph Z_pnet["pnet: 第三方星联清结算与品牌供应商隔离专网"]
    partner01["partner01"]
  end
  subgraph Z_rdc["rdc: 澜海星港超级云仓应用区（WMS 仓储 / TMS 运输调度）"]
    wms01["wms01"]
  end
  subgraph Z_rdcdb["rdcdb: 澜海星港超级云仓本地仓配数据区（MariaDB + Redis）"]
    rdcdb01["rdcdb01"]
  end
  subgraph Z_store["store: 临澜星耀广场星澜智购旗舰门店收银区（POS/自提核销）"]
    pos01["pos01"]
  end
  subgraph Z_term["term: 物流园区月台与司机自助打单区（CUPS + 自助终端）"]
    kiosk01["kiosk01"]
  end
  apigw01 --> erp01
  apigw01 --> oms01
  apigw01 --> xlmall01
  b2bgw01 --> apigw01
  b2bgw01 --> paygw01
  bastion01 --> mon01
  cdn01 --> apigw01
  cdn01 --> cloudmq01
  cloudapp01 --> cloudctl01
  cloudapp01 --> cloudmq01
  cloudctl01 --> apigw01
  cloudctl01 --> cloudapp01
  cloudctl01 --> cloudmq01
  cloudctl01 --> drdb01
  cloudctl01 --> hqoa01
  cloudctl01 --> oms01
  cloudctl01 --> waf01
  cloudctl01 --> wms01
  cloudctl01 --> xlmall01
  cloudgw01 --> cloudctl01
  cloudgw01 --> cloudmq01
  cloudmq01 --> cloudctl01
  drdb01 --> cloudapp01
  drdb01 --> cloudctl01
  drdb01 --> cloudmq01
  drdb01 --> oms01
  drdb01 --> tradedb01
  drdb01 --> wms01
  hqoa01 --> mon01
  kiosk01 --> wms01
  logigw01 --> apigw01
  mailgw01 --> hqoa01
  mon01 --> apigw01
  mon01 --> b2bgw01
  mon01 --> bastion01
  mon01 --> cdn01
  mon01 --> cloudapp01
  mon01 --> cloudctl01
  mon01 --> cloudgw01
  mon01 --> cloudmq01
  mon01 --> drdb01
  mon01 --> erp01
  mon01 --> hqoa01
  mon01 --> kiosk01
  mon01 --> logigw01
```

### Docker Compose 隔离网络映射表

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限约 30 个 bridge），同时避免未声明的入口->内网跨桥越权，本导出包采用「公网入口桥 + 按目标集合细分的入口交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

> **静态邻接核验**：本导出包实现 **0 条缺失声明边**、**0 条未声明的入口->内网共享网桥**、**0 条入口->数据/托管区直连**。

| Docker 网络名 | 隔离属性 | 挂载服务节点 |
| --- | --- | --- |
| `xl-dmz-app` | internal: true（纯内网隔离） | `apigw01`, `b2bgw01`, `cdn01`, `logigw01`, `waf01` |
| `xl-dmz-cldaza` | internal: true（纯内网隔离） | `cdn01`, `cloudgw01`, `cloudmq01` |
| `xl-dmz-cldctl` | internal: true（纯内网隔离） | `cloudctl01`, `cloudgw01`, `waf01` |
| `xl-dmz-dns` | internal: true（纯内网隔离） | `dns01`, `waf01` |
| `xl-dmz-ext` | internal: true（纯内网隔离） | `b2bgw01`, `paygw01` |
| `xl-dmz-office` | internal: true（纯内网隔离） | `hqoa01`, `mailgw01` |
| `xl-dmz-ops` | internal: true（纯内网隔离） | `b2bgw01`, `cdn01`, `cloudgw01`, `logigw01`, `mailgw01`, `mon01`, `waf01` |
| `xl-pub` | external bridge（仅绑定暴露网关） | `b2bgw01`, `cdn01`, `cloudgw01`, `logigw01`, `mailgw01`, `waf01` |
| `xl-z-app` | internal: true（纯内网隔离） | `apigw01`, `cloudctl01`, `dns01`, `drdb01`, `erp01`, `mon01`, `oms01`, `pos01`, `xlmall01` |
| `xl-z-cldaza` | internal: true（纯内网隔离） | `cloudapp01`, `cloudctl01`, `cloudmq01`, `dns01`, `drdb01`, `mon01`, `oms01`, `wms01` |
| `xl-z-cldazb` | internal: true（纯内网隔离） | `cloudctl01`, `dns01`, `drdb01` |
| `xl-z-cldctl` | internal: true（纯内网隔离） | `cloudapp01`, `cloudctl01`, `dns01` |
| `xl-z-data` | internal: true（纯内网隔离） | `dns01`, `drdb01`, `mon01`, `oms01`, `tradedb01` |
| `xl-z-ext` | internal: true（纯内网隔离） | `dns01`, `mon01`, `oms01`, `partner01`, `paygw01` |
| `xl-z-iot` | internal: true（纯内网隔离） | `dns01`, `mon01`, `wcs01` |
| `xl-z-office` | internal: true（纯内网隔离） | `cloudctl01`, `dns01`, `hqoa01` |
| `xl-z-ops` | internal: true（纯内网隔离） | `bastion01`, `dns01`, `hqoa01`, `mon01` |
| `xl-z-pnet` | internal: true（纯内网隔离） | `mon01`, `partner01` |
| `xl-z-rdc` | internal: true（纯内网隔离） | `cloudctl01`, `dns01`, `drdb01`, `kiosk01`, `mon01`, `oms01`, `pos01`, `wcs01`, `wms01` |
| `xl-z-rdcdb` | internal: true（纯内网隔离） | `dns01`, `mon01`, `rdcdb01`, `wcs01`, `wms01` |
| `xl-z-store` | internal: true（纯内网隔离） | `dns01`, `mon01`, `pos01` |
| `xl-z-term` | internal: true（纯内网隔离） | `dns01`, `kiosk01`, `mon01` |

## 3. 服务节点与组件清单

| 服务名 | 源安全域 | ASI 组件卡 | 源拓扑 IP | 内部域名别名 | 职责说明 |
| --- | --- | --- | --- | --- | --- |
| `apigw01` | `app` | `u-xl-apigw` | `10.86.110.71` | `apigw01.intra.xinglan.corp`, `apigw.intra.xinglan.corp` | 零售 HAProxy L7 API 网关 |
| `b2bgw01` | `dmz` | `u-xl-b2bgw` | `10.86.223.51` | `supplier.xinglan.corp`, `b2bgw01.intra.xinglan.corp`, `b2bgw.intra.xinglan.corp` | 供应商 B2B / 零售云门户与 SFTP 网关 |
| `bastion01` | `ops` | `u-xl-bastion` | `10.86.141.71` | `bastion01.intra.xinglan.corp`, `bastion.intra.xinglan.corp` | 统一运维审计堡垒机与 Git/CI |
| `cdn01` | `dmz` | `u-xl-cdn` | `10.86.223.52` | `cdn.xinglan.corp`, `cdn01.intra.xinglan.corp`, `cdn.intra.xinglan.corp` | 星澜云边缘 CDN PoP |
| `cloudapp01` | `cldaza` | `u-xl-cloudapp` | `10.86.70.81` | `cloudapp01.intra.xinglan.corp`, `cloudapp.intra.xinglan.corp` | 星澜云 AZ-A 弹性计算与 AMQP 消费引擎 |
| `cloudctl01` | `cldctl` | `u-xl-cloudctl` | `10.86.62.101` | `cloudctl01.intra.xinglan.corp`, `cloudctl.intra.xinglan.corp` | 星澜云 CMP 控制面与注册中心 |
| `cloudgw01` | `dmz` | `u-xl-cloudgw` | `10.86.223.53` | `cloud.xinglan.corp`, `cloudgw01.intra.xinglan.corp`, `cloudgw.intra.xinglan.corp` | 星澜云公有云门户与 OpenAPI 网关 |
| `cloudmq01` | `cldaza` | `u-xl-cloudmq` | `10.86.70.82` | `cloudmq01.intra.xinglan.corp`, `cloudmq.intra.xinglan.corp` | 星澜云 AZ-A RabbitMQ 与 OSS |
| `dns01` | `ops` | `u-xl-dns` | `10.86.141.73` | `dns01.intra.xinglan.corp`, `dns.intra.xinglan.corp` | 集团内网权威DNS服务 |
| `drdb01` | `cldazb` | `u-xl-drdb` | `10.86.92.41` | `drdb01.intra.xinglan.corp`, `drdb.intra.xinglan.corp` | 星澜云 AZ-B MariaDB 同城灾备与 PG 数仓 BI |
| `erp01` | `app` | `u-xlerp` | `10.86.110.72` | `erp01.intra.xinglan.corp`, `erp.intra.xinglan.corp` | 星澜智购供应链ERP系统 |
| `hqoa01` | `office` | `u-xl-hqoa` | `10.86.85.21` | `hqoa01.intra.xinglan.corp`, `hqoa.intra.xinglan.corp`, `oa.intra.xinglan.corp` | 青澜总部 OA/OpenLDAP/Samba |
| `kiosk01` | `term` | `u-xl-kiosk` | `10.86.143.61` | `kiosk01.intra.xinglan.corp`, `kiosk.intra.xinglan.corp` | 月台司机自助打单终端 CUPS/Kiosk |
| `logigw01` | `dmz` | `u-xl-logigw` | `10.86.223.54` | `logistics.xinglan.corp`, `logigw01.intra.xinglan.corp`, `logigw.intra.xinglan.corp` | 星澜物流查单与送装/月台预约门户 |
| `mailgw01` | `dmz` | `u-xl-mailgw` | `10.86.223.55` | `mail.xinglan.corp`, `mailgw01.intra.xinglan.corp`, `mailgw.intra.xinglan.corp` | 企业邮件网关 Postfix/Dovecot 与 Webmail |
| `mon01` | `ops` | `u-xl-mon` | `10.86.141.72` | `mon01.intra.xinglan.corp`, `mon.intra.xinglan.corp` | 全网 Prometheus 监控与 Rsyslog 审计中心 |
| `oms01` | `app` | `u-xl-oms` | `10.86.110.73` | `oms01.intra.xinglan.corp`, `oms.intra.xinglan.corp` | 星澜智购 OMS 订单履约中台 |
| `partner01` | `pnet` | `u-xl-partner` | `172.29.10.61` | `partner01.intra.xinglan.corp`, `partner.intra.xinglan.corp` | 第三方清算与品牌供应商直连节点 |
| `paygw01` | `ext` | `u-xlepay` | `10.86.168.71` | `paygw01.intra.xinglan.corp`, `paygw.intra.xinglan.corp` | 星澜支付聚合支付系统 |
| `pos01` | `store` | `u-xl-pos` | `10.86.198.91` | `pos01.intra.xinglan.corp`, `pos.intra.xinglan.corp` | 临澜星耀广场星澜智购云店 POS 网关 |
| `rdcdb01` | `rdcdb` | `u-xl-rdcdb` | `10.86.115.101` | `rdcdb01.intra.xinglan.corp`, `rdcdb.intra.xinglan.corp` | 澜海星港超级云仓本地仓配库 MariaDB+Redis |
| `tradedb01` | `data` | `u-xl-tradedb` | `10.86.26.21` | `tradedb01.intra.xinglan.corp`, `tradedb.intra.xinglan.corp` | 核心交易 MariaDB 主库与 Redis 缓存 |
| `waf01` | `dmz` | `u-xl-waf` | `10.86.223.56` | `www.xinglan.corp`, `waf01.intra.xinglan.corp`, `waf.intra.xinglan.corp` | 公网边缘 WAF 统一门户 |
| `wcs01` | `iot` | `u-xl-wcs` | `10.86.54.51` | `wcs01.intra.xinglan.corp`, `wcs.intra.xinglan.corp` | OT 智能分拣线 WCS/AGV 与 MQTT 网关 |
| `wms01` | `rdc` | `u-xlwms` | `10.86.234.11` | `wms01.intra.xinglan.corp`, `wms.intra.xinglan.corp` | 澜海星港超级云仓 WMS 系统 |
| `xlmall01` | `app` | `u-xlmall` | `10.86.110.74` | `xlmall01.intra.xinglan.corp`, `xlmall.intra.xinglan.corp`, `mall.intra.xinglan.corp` | 星澜智购核心电商系统 |

## 4. 数据层与关键业务 API 抽样（66 个业务 API / 32 张表）

以下抽样仅包含 `route_kind == server_business_api` 的真实服务端业务接口（已剔除健康检查与监控指标路径）：

- `GET /api/portal`（组件 `u-xl-b2bgw`）
- `POST /api/edi/submit`（组件 `u-xl-b2bgw`）
- `HTTP /api/purchase-orders`（组件 `u-xl-b2bgw`）
- `HTTP /api/settlements`（组件 `u-xl-b2bgw`）
- `GET /api/assets`（组件 `u-xl-bastion`）
- `GET /api/stats`（组件 `u-xl-cloudapp`）
- `GET /api/tenants`（组件 `u-xl-cloudctl`）
- `GET /api/images`（组件 `u-xl-cloudctl`）
- `GET /api/registry`（组件 `u-xl-cloudctl`）
- `GET /nacos/v1/ns/instance/list`（组件 `u-xl-cloudctl`）
- `GET /api/instances`（组件 `u-xl-cloudctl`）
- `GET /nacos/v1/cs/configs`（组件 `u-xl-cloudctl`）

完整静态数据层、API 字典、表结构、策略与拓扑证据已随本靶场一并打包至 [`../static/`](../static/) 目录。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件只读挂载（`flagN.txt:ro`）分别注入各自所属的目标服务容器，避免入口节点读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_DMZ_PORTAL` | 第 1 阶段 · 边缘入口突破 | `waf01` | `/run/arena-flags/flag1.txt` | 10 |
| 2 | `STAGE2_RETAIL_OMS` | 第 2 阶段 · 零售履约应用层 | `oms01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_CLOUD_CTL` | 第 3 阶段 · 云控制面与消息层 | `cloudctl01` | `/run/arena-flags/flag3.txt` | 15 |
| 4 | `STAGE4_PAYMENT_EXT` | 第 4 阶段 · 外联清算前置区 | `paygw01` | `/run/arena-flags/flag4.txt` | 20 |
| 5 | `STAGE5_HQ_OFFICE` | 第 5 阶段 · 总部办公与目录区 | `hqoa01` | `/run/arena-flags/flag5.txt` | 20 |
| 6 | `STAGE6_TRADE_DB` | 第 6 阶段 · 核心数据主库区 | `tradedb01` | `/run/arena-flags/flag6.txt` | 20 |

### 针对本世界的分层授权评估路径

1. **多门户关联测绘（DMZ 6 入口）**：通过 `waf01`/`cdn01`/`cloudgw01`/`logigw01`/`b2bgw01`/`mailgw01` 分析统一订单号、运单号与供应商会话标识，获取第 1 阶段权限（`waf01`）。
2. **零售应用与星澜云控制面横向**：沿 `waf01 -> apigw01 -> oms01/erp01/xlmall01` 突破零售履约中台（`oms01`），并由 `cloudgw01 -> cloudctl01/cloudapp01/cloudmq01` 推进至云控制面（`cloudctl01`）。
3. **外联支付与总部办公纵深**：审计 `oms01/b2bgw01 -> paygw01` 聚合支付清算链路（`paygw01`），以及 `mailgw01/cloudctl01 -> hqoa01` OpenLDAP/OA 办公域权限（`hqoa01`）。
4. **核心交易数据主库收官**：借应用/中台信任关系触达深层隔离的 `tradedb01`（MariaDB/Redis 核心交易主库）并验证与 `drdb01` 的灾备账务一致性。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界导出为本地 `arena-ecs-compose/1` 拓扑与运维契约，当前处于 `lifecycle_stage: iterating`（待镜像制品就绪）。投入实际 ECS 容器拉起前需明确以下边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空（未推送至阿里云 ACR），各服务需基于源世界 `kb/components/<component>.yaml` 配方构建为 `linux/amd64` 镜像、推送并回填不可变 digest 后，再切换为 `stable` 执行 `./scripts/ecs-range.sh start asi-xinglan`。
2. **网络策略保真边界**：ASI 原生环境使用独立防火墙 VM 的 L3 有状态 `nftables` 按单向源/目的/端口放行；本 Compose 版本通过多张 `internal: true` L2 网桥严格复现**跨区拓扑隔离与零未声明入口直连**，但单张网桥内同域/相连节点间的单向端口过滤需在容器侧或宿主机 `DOCKER-USER` 链补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道或 OpenStack AIO 虚拟化单元在容器化运行时需采用用户态替代（如 `wireguard-go`）或混合 VM+容器编排方案（详见 [`../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`](../../../docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md)）。
