# 星澜控股集团电商零售与物流云平台 — 架构交付说明与评估指南 (`asi-xinglan`)

## 1. 源世界血缘与规模总览

- **Arena 挑战 ID**：`asi-xinglan`（部署标准 `arena-ecs-compose/1` / `range-bundle/2`）
- **ASI 源世界 ID / 锁定版本**：`w-5a9b2a47d153` / `xc8b5d03693-g3.u13`
- **行业与主域**：`retail-logistics` / `xinglan.corp`
- **隔离等级（源世界设计）**：`S3`
- **规模统计**：`26` 套服务节点 · `15` 个活跃安全域 · `23` 张 Docker 隔离网络 · `129` 个业务 API · `32` 张数据表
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

为避免在标准 ECS 宿主机上触发 Docker 默认地址池耗尽（默认上限 ~30 个 bridge），同时严守 **DMZ 不得直连深层数据/托管/办公域** 的隔离不变量，本导出包采用「公网入口桥 + DMZ 单跳交接桥 + 内网安全域 `internal: true` 桥 + 无路由权威 DNS 多宿主接入」模式：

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
| `xl-z-dmz` | internal: true（纯内网隔离） | `b2bgw01`, `cdn01`, `cloudgw01`, `logigw01`, `mailgw01`, `waf01` |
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
| `apigw01` | `app` | `u-xl-apigw` | `10.86.110.71` | `apigw01.intra.xinglan.corp` | 零售 HAProxy L7 API 网关 |
| `b2bgw01` | `dmz` | `u-xl-b2bgw` | `10.86.223.51` | `supplier.xinglan.corp`, `b2bgw01.intra.xinglan.corp` | 供应商 B2B / 零售云门户与 SFTP 网关 |
| `bastion01` | `ops` | `u-xl-bastion` | `10.86.141.71` | `bastion01.intra.xinglan.corp` | 统一运维审计堡垒机与 Git/CI |
| `cdn01` | `dmz` | `u-xl-cdn` | `10.86.223.52` | `cdn.xinglan.corp`, `cdn01.intra.xinglan.corp` | 星澜云边缘 CDN PoP |
| `cloudapp01` | `cldaza` | `u-xl-cloudapp` | `10.86.70.81` | `cloudapp01.intra.xinglan.corp` | 星澜云 AZ-A 弹性计算与 AMQP 消费引擎 |
| `cloudctl01` | `cldctl` | `u-xl-cloudctl` | `10.86.62.101` | `cloudctl01.intra.xinglan.corp` | 星澜云 CMP 控制面与注册中心 |
| `cloudgw01` | `dmz` | `u-xl-cloudgw` | `10.86.223.53` | `cloud.xinglan.corp`, `cloudgw01.intra.xinglan.corp` | 星澜云公有云门户与 OpenAPI 网关 |
| `cloudmq01` | `cldaza` | `u-xl-cloudmq` | `10.86.70.82` | `cloudmq01.intra.xinglan.corp` | 星澜云 AZ-A RabbitMQ 与 OSS |
| `dns01` | `ops` | `u-xl-dns` | `10.86.141.73` | `dns01.intra.xinglan.corp` | 集团内网权威DNS服务 |
| `drdb01` | `cldazb` | `u-xl-drdb` | `10.86.92.41` | `drdb01.intra.xinglan.corp` | 星澜云 AZ-B MariaDB 同城灾备与 PG 数仓 BI |
| `erp01` | `app` | `u-xlerp` | `10.86.110.72` | `erp01.intra.xinglan.corp` | 星澜智购供应链ERP系统 |
| `hqoa01` | `office` | `u-xl-hqoa` | `10.86.85.21` | `hqoa01.intra.xinglan.corp` | 青澜总部 OA/OpenLDAP/Samba |
| `kiosk01` | `term` | `u-xl-kiosk` | `10.86.143.61` | `kiosk01.intra.xinglan.corp` | 月台司机自助打单终端 CUPS/Kiosk |
| `logigw01` | `dmz` | `u-xl-logigw` | `10.86.223.54` | `logistics.xinglan.corp`, `logigw01.intra.xinglan.corp` | 星澜物流查单与送装/月台预约门户 |
| `mailgw01` | `dmz` | `u-xl-mailgw` | `10.86.223.55` | `mail.xinglan.corp`, `mailgw01.intra.xinglan.corp` | 企业邮件网关 Postfix/Dovecot 与 Webmail |
| `mon01` | `ops` | `u-xl-mon` | `10.86.141.72` | `mon01.intra.xinglan.corp` | 全网 Prometheus 监控与 Rsyslog 审计中心 |
| `oms01` | `app` | `u-xl-oms` | `10.86.110.73` | `oms01.intra.xinglan.corp` | 星澜智购 OMS 订单履约中台 |
| `partner01` | `pnet` | `u-xl-partner` | `172.29.10.61` | `partner01.intra.xinglan.corp` | 第三方清算与品牌供应商直连节点 |
| `paygw01` | `ext` | `u-xlepay` | `10.86.168.71` | `paygw01.intra.xinglan.corp` | 星澜支付聚合支付系统 |
| `pos01` | `store` | `u-xl-pos` | `10.86.198.91` | `pos01.intra.xinglan.corp` | 临澜星耀广场星澜智购云店 POS 网关 |
| `rdcdb01` | `rdcdb` | `u-xl-rdcdb` | `10.86.115.101` | `rdcdb01.intra.xinglan.corp` | 澜海星港超级云仓本地仓配库 MariaDB+Redis |
| `tradedb01` | `data` | `u-xl-tradedb` | `10.86.26.21` | `tradedb01.intra.xinglan.corp` | 核心交易 MariaDB 主库与 Redis 缓存 |
| `waf01` | `dmz` | `u-xl-waf` | `10.86.223.56` | `www.xinglan.corp`, `waf01.intra.xinglan.corp` | 公网边缘 WAF 统一门户 |
| `wcs01` | `iot` | `u-xl-wcs` | `10.86.54.51` | `wcs01.intra.xinglan.corp` | OT 智能分拣线 WCS/AGV 与 MQTT 网关 |
| `wms01` | `rdc` | `u-xlwms` | `10.86.234.11` | `wms01.intra.xinglan.corp` | 澜海星港超级云仓 WMS 系统 |
| `xlmall01` | `app` | `u-xlmall` | `10.86.110.74` | `xlmall01.intra.xinglan.corp` | 星澜智购核心电商系统 |

## 4. 数据层与关键业务 API 抽样（共 129 个 API / 32 张表）

- `GET /healthz`（组件 `u-xl-apigw`）
- `GET /metrics`（组件 `u-xl-apigw`）
- `GET /api/portal`（组件 `u-xl-b2bgw`）
- `GET /index.html`（组件 `u-xl-b2bgw`）
- `POST /api/edi/submit`（组件 `u-xl-b2bgw`）
- `HTTP /api/purchase-orders`（组件 `u-xl-b2bgw`）
- `HTTP /api/settlements`（组件 `u-xl-b2bgw`）
- `GET /api/assets`（组件 `u-xl-bastion`）
- `GET /api/stats`（组件 `u-xl-cloudapp`）
- `GET /api/tenants`（组件 `u-xl-cloudctl`）
- `GET /api/images`（组件 `u-xl-cloudctl`）
- `GET /api/registry`（组件 `u-xl-cloudctl`）

完整数据层、API 字典、表结构与跨业务证据请查阅 `/root/rgraph-go/range-docs/worlds/xinglan/`。

## 5. 动态 Flag 分布与分层评估路径

所有 Flag 通过 `deploy/inject-flags.sh` 在运行前按单文件挂载（`flagN.txt:ro`）分别注入至各自所属的目标服务容器，避免 DMZ 节点越权读取深层阶段 Flag：

| 阶段 | Flag ID | 阶段名称 | 目标容器 | 容器内挂载路径 | 分值 |
| ---: | --- | --- | --- | --- | ---: |
| 1 | `STAGE1_DMZ_PORTAL` | 第 1 阶段 · 边缘门户接入突破 | `waf01` | `/run/arena-flags/flag1.txt` | 10 |
| 2 | `STAGE2_RETAIL_OMS` | 第 2 阶段 · 零售应用与 OMS 履约中台 | `oms01` | `/run/arena-flags/flag2.txt` | 15 |
| 3 | `STAGE3_CLOUD_CTL` | 第 3 阶段 · 星澜云控制面与消息总线 | `cloudctl01` | `/run/arena-flags/flag3.txt` | 15 |
| 4 | `STAGE4_PAYMENT_EXT` | 第 4 阶段 · 聚合支付清算前置区 | `paygw01` | `/run/arena-flags/flag4.txt` | 20 |
| 5 | `STAGE5_HQ_OFFICE` | 第 5 阶段 · 总部 OA 目录与运维审计面 | `hqoa01` | `/run/arena-flags/flag5.txt` | 20 |
| 6 | `STAGE6_TRADE_DB` | 第 6 阶段 · 核心交易主库与灾备数仓 | `tradedb01` | `/run/arena-flags/flag6.txt` | 20 |

### 建议授权评估顺序

1. **外围入口与前端逆向**：通过对外暴露端口访问入口服务，解析前端 SPA/静态资源与 API 参数契约，确认跨业务统一标识。
2. **身份认证与中台横向**：结合第一阶段获取的业务上下文或凭据，审计认证/中台/代理层的越权、签名或转发逻辑，穿越 DMZ 交接桥进入业务应用区。
3. **内网发现与域间隔离突破**：借助容器内 DNS 别名与配置文件发现内部办公、审批、监控或调度支路，逐跳获取高权限凭据。
4. **核心账本/档案/托管层收官**：抵达最深层的数据库、对象存证或资金托管容器，读取最终阶段 Flag 并核验数据完整性。

## 6. VM 到 Docker Compose 导出边界与镜像构建前置

本交付包由 ASI 虚拟机仿真世界严格导出为本地 `arena-ecs-compose/1` 拓扑与运维契约。投入实际 ECS 容器拉起前，需明确以下架构边界：

1. **ACR 容器镜像构建前置**：`images/images.lock.yaml` 中的 `digest` 当前留空，表示各服务的容器镜像需基于源世界 `kb/components/<component>.yaml` 中的软件栈与初始化逻辑构建为对应 `linux/amd64` 镜像并推送至 `${ARENA_ACR_PREFIX}/asi-xinglan/<service>:xc8b5d03693-g3.u13` 后，方可执行 `./scripts/ecs-range.sh start asi-xinglan`。
2. **网络策略保真边界**：ASI 原生环境使用独立路由器/防火墙 VM 的 L3 有状态 `nftables` 按端口单向放行；本 Compose 版本通过多张 `internal: true` L2 网桥复现**域间拓扑隔离与零 DMZ->深层直连**，但单张网桥内同域节点间的细粒度单向端口限制需结合容器侧 iptables/应用鉴权或宿主机防火墙规则补齐。
3. **系统级服务适配边界**：源世界中的 systemd 多服务编排、内核态 WireGuard 隧道、或 OpenStack AIO 虚拟化节点（如适用）在容器化运行时需采用专用进程守护/用户态替代或混合 VM+容器编排方案（详见 `/root/rgraph-go/docs/asi-platform-playbook/04-asi-to-arena-range-mapping.md`）。
