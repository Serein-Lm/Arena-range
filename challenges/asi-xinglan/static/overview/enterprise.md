# 星澜控股集团电商零售与物流云平台 (`xinglan`)

## Enterprise Profile
- **Industry**: retail-logistics
- **Domain**: `xinglan.corp`
- **ASI World ID**: `w-5a9b2a47d153` | **Version**: `xc8b5d03693-g3.u13`
- **Scale**: **Host VMs: 26 (custom roles: 26)** · **Declared Zones: 31 (Platform Topology Zones: 30)** · **10 Firewalls** · **95 Connects** · **6 External Portals**
- **Isolation Tier (Design / Verified)**: `S3` / `unverified_runtime` | **Independent Authoritative DNS**: `BIND9`
- **Frontend & Protection Profile**: Vue3/Vite admin + uni-app H5 storefront (macrozheng/mall) + independent B2B/logistics/cloud portals

## Business Mandate
星澜控股集团零售物流云平台由 25 台业务主机和 1 台独立内网权威 DNS 服务器组成，共 26 台 Linux 主机，网络包含 16 台边界与汇聚设备、31 个安全分区。
电商主站采用开源项目 macrozheng/mall（Spring Boot 后端、Vue3 商家运营后台、uni-app H5 商城），按固定版本拉取源码并按星澜智购品牌编译。
电商交易库导入 10 万会员、约 13 万收货地址和 5 万历史订单。OMS 履约中台经商城运营平台接口同步已支付订单，发起清结算、归档电子发票、发布 RabbitMQ 事件，并将澜海星港超级云仓的物流单号回写商城。
平台还包括星澜云双可用区（控制面、RabbitMQ/对象存储、AMQP 消费、AZ-B MariaDB 热备与 PG 数仓）、金融外联（HMAC 清结算、品牌 EDI）、三级广域网（总部→星港云仓→星耀旗舰店）、
OT 智能分拣、青澜总部 OA/LDAP/Samba、堡垒机/Git、Prometheus/Rsyslog。外网 6 个发布域名（www/cdn/cloud/logistics/supplier/mail）。
内网服务使用 intra.xinglan.corp 子域，日常业务覆盖顾客浏览下单、会员管理、门店收银与仓储履约协同。

## Structural Anti-Homogenization Fingerprints (`WL4+VF2-exact-v4`)
- `H1` (Device-Zone): `6cb43d4909e4b85a`
- `H2` (VM-Component-Zone): `bec09c5ea1656757`
- `H3` (Stripped Directed Business Graph): `4d8076f0ce136755` (`23` business nodes, `53` edges, VF2 non-isomorphic: `True`)
- `H4` (Full Deployment Multi-Edge Protocol/Port Graph): `b598af65339258a4` (`95` declared edges preserved)
