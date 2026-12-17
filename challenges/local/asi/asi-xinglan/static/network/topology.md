# Network Architecture & Firewall Depth — 星澜控股集团电商零售与物流云平台 (`xinglan`)

## Network Zones & Subnet Reconciliation (31 Declared Zones)

> Declared subnets come from `kb/networks/*.yaml`; live platform subnets are dynamically allocated by ASI per version and archived verbatim in `raw/platform_receipts/xinglan/version_topology.json`.

| Zone | Role | Declared Subnet | Live Platform Subnet | Live GW | Title |
|---|---|---|---|---|---|
| `inet` | `internet` | `203.0.113.0/24` | `203.0.113.0/24` | `203.0.113.2` | 互联网公网区 |
| `dmz` | `dmz` | `10.30.10.0/24` | `10.86.223.0/24` | `10.86.223.1` | 集团互联网公网 DMZ 区（6 大公网入口网关） |
| `core` | `transit` | `10.30.11.0/24` | `10.86.14.0/24` | `10.86.14.2` | 出口防火墙-集团核心防火墙互联段 |
| `office` | `office` | `10.30.20.0/24` | `10.86.85.0/24` | `10.86.85.1` | 临澜青澜总部协同办公区（OA/OpenLDAP/Samba） |
| `ops` | `ops` | `10.30.21.0/24` | `10.86.141.0/24` | `10.86.141.1` | 安全运维与可观测性审计区（堡垒机/Git/Prometheus/Rsyslog/内网权威 DNS） |
| `dctr` | `dctr` | `10.30.30.0/24` | `10.86.16.0/24` | `10.86.16.1` | 集团核心-零售数据中心互联段 |
| `app` | `app` | `10.30.31.0/24` | `10.86.110.0/24` | `10.86.110.1` | 智慧零售核心应用区（API网关/商城/OMS/ERP） |
| `data` | `data` | `10.30.32.0/24` | `10.86.26.0/24` | `10.86.26.1` | 智慧零售核心数据区（MariaDB 主库/Redis 缓存） |
| `cloudtr` | `cloudtr` | `10.30.40.0/24` | `10.86.208.0/24` | `10.86.208.2` | 集团核心-星澜云 AZ-A 边界防火墙互联段 |
| `cldfab` | `cldfab` | `10.30.41.0/24` | `10.86.205.0/24` | `10.86.205.1` | 星澜云防火墙-云核心交换机汇聚段 |
| `cldctl` | `cldctl` | `10.30.42.0/24` | `10.86.62.0/24` | `10.86.62.1` | 星澜云控制面区（CMP 控制台/微服务注册配置中心） |
| `cldaza` | `cldaza` | `10.30.43.0/24` | `10.86.70.0/24` | `10.86.70.1` | 星澜云 AZ-A 生产资源池（RabbitMQ/OSS + 弹性计算消费引擎） |
| `drhq` | `drhq` | `10.30.45.0/24` | `10.86.29.0/24` | `10.86.29.2` | 主中心核心-同城 DWDM 光纤专线入段 |
| `drsite` | `drsite` | `10.30.46.0/24` | `10.86.181.0/24` | `10.86.181.1` | 同城 DWDM 光纤专线-灾备中心防火墙出段 |
| `cldazb` | `cldazb` | `10.30.44.0/24` | `10.86.92.0/24` | `10.86.92.1` | 星澜云 AZ-B 同城灾备与大数据区（MariaDB 热备从库 + PG 数仓 BI） |
| `exttr` | `exttr` | `10.30.50.0/24` | `10.86.50.0/24` | `10.86.50.1` | 集团核心-外联边界防火墙互联段 |
| `ext` | `external` | `10.30.51.0/24` | `10.86.168.0/24` | `10.86.168.1` | 金融支付清算与品牌 EDI 外联前置区（星澜支付聚合平台） |
| `pnet` | `partner` | `172.26.52.0/24` | `172.29.10.0/24` | `172.29.10.1` | 第三方星联清结算与品牌供应商隔离专网 |
| `wantr` | `wantr` | `10.30.60.0/24` | `10.86.126.0/24` | `10.86.126.1` | 集团核心-广域网防火墙互联段 |
| `wanhq` | `wanhq` | `10.30.61.0/24` | `10.86.161.0/24` | `10.86.161.1` | 总部广域网 MPLS 专线入段 |
| `wanrdc` | `wanrdc` | `10.30.62.0/24` | `10.86.23.0/24` | `10.86.23.2` | 澜海星港超级云仓 MPLS 专线出段 |
| `rdctr` | `rdctr` | `10.30.63.0/24` | `10.86.215.0/24` | `10.86.215.1` | 云仓防火墙-园区核心交换机互联段 |
| `rdc` | `rdc` | `10.30.64.0/24` | `10.86.234.0/24` | `10.86.234.1` | 澜海星港超级云仓应用区（WMS 仓储 / TMS 运输调度） |
| `rdcdb` | `rdcdb` | `10.30.65.0/24` | `10.86.115.0/24` | `10.86.115.1` | 澜海星港超级云仓本地仓配数据区（MariaDB + Redis） |
| `term` | `term` | `10.30.66.0/24` | `10.86.143.0/24` | `10.86.143.1` | 物流园区月台与司机自助打单区（CUPS + 自助终端） |
| `whtr` | `ptr` | `10.30.67.0/24` | `10.86.108.0/24` | `10.86.108.2` | 云仓核心交换-智能分拣 OT 防火墙互联段 |
| `iot` | `iot` | `10.30.68.0/24` | `10.86.54.0/24` | `10.86.54.1` | 智能分拣与冷链传感 OT 隔离区（WCS/AGV/MQTT） |
| `wanrs` | `wanrs` | `10.30.71.0/24` | `10.86.96.0/24` | `10.86.96.2` | 星港云仓→旗舰门店 MPLS 二级专线入段 |
| `wanst` | `wanst` | `10.30.72.0/24` | `10.86.249.0/24` | `10.86.249.2` | 旗舰门店 MPLS 二级专线出段 |
| `store` | `branch` | `10.30.73.0/24` | `10.86.198.0/24` | `10.86.198.1` | 临澜星耀广场星澜智购旗舰门店收银区（POS/自提核销） |
| `mgmt` | `mgmt` | `10.10.99.0/24` | `-` | `-` | 平台管理与健康探测区 |

## Network Devices (16 total, 10 firewalls/gateways)

| Device | Component | Attached Zones | Title |
|---|---|---|---|
| `isp01` | `isp-router` | `inet` | 运营商公网骨干路由器（带公网 DNS） |
| `fw-edge` | `edge-firewall` | `inet, dmz, core` | 集团互联网出口边界防火墙（NAT/DMZ 隔离） |
| `fw-core` | `core-firewall` | `core, office, ops, dctr, cloudtr, drhq, exttr, wantr, mgmt` | 星澜控股集团总部核心防火墙 |
| `fw-dc` | `dc-firewall` | `dctr, app, data` | 智慧零售核心数据中心防火墙 |
| `fw-cloud` | `dc-firewall` | `cloudtr, cldfab` | 星澜云 AZ-A 生产区安全边界防火墙 |
| `sw-cloud` | `core-switch` | `cldfab, cldctl, cldaza` | 星澜云 AZ-A 数据中心核心汇聚交换机（控制面 / AZ-A 资源池） |
| `dwdm-dr` | `isp-router` | `drhq, drsite` | 同城灾备 DWDM 波分复用光纤专线（主中心↔北岸 AZ-B 灾备中心） |
| `fw-dr` | `dc-firewall` | `drsite, cldazb` | 星澜云 AZ-B 同城灾备中心独立边界防火墙 |
| `fw-ext` | `partner-firewall` | `exttr, ext, pnet` | 支付清算与品牌供应链外联边界防火墙 |
| `fw-wan` | `wan-firewall` | `wantr, wanhq` | 集团广域网 MPLS 专线汇聚防火墙 |
| `mpls-rdc` | `isp-router` | `wanhq, wanrdc` | 运营商 MPLS 一级骨干专线（总部↔澜海星港超级云仓） |
| `fw-rdc` | `branch-firewall` | `wanrdc, rdctr` | 澜海星港超级云仓园区边界防火墙 |
| `sw-rdc` | `core-switch` | `rdctr, rdc, rdcdb, term, whtr, wanrs` | 澜海星港超级云仓园区核心汇聚交换机（WMS/仓配库/月台终端/OT接入/门店专线） |
| `fw-whse` | `ot-firewall` | `whtr, iot` | 星港云仓智能分拣 OT 边界防火墙 |
| `mpls-store` | `isp-router` | `wanrs, wanst` | 运营商 MPLS 二级区域专线（星港云仓↔星耀旗舰云店） |
| `fw-store` | `branch-firewall` | `wanst, store` | 临澜星耀广场星澜智购旗舰门店边界防火墙 |

## Service Connectivity & Multi-Hop Firewall Traversal (95 Links)

| Source (Zone) | Target (Zone) | Link Type | Ports | Firewall Hops |
|---|---|---|---|---|
| `waf` (`dmz`) | `apigw` (`app`) | `tcp` | `tcp/8000` | `fw-edge -> fw-core -> fw-dc` |
| `waf` (`dmz`) | `cdn` (`dmz`) | `tcp` | `tcp/80,tcp/443` | `same-zone` |
| `waf` (`dmz`) | `cloudctl` (`cldctl`) | `tcp` | `tcp/8443` | `fw-edge -> fw-core -> fw-cloud -> sw-cloud` |
| `cdn` (`dmz`) | `cloudmq` (`cldaza`) | `tcp` | `tcp/9000` | `fw-edge -> fw-core -> fw-cloud -> sw-cloud` |
| `cdn` (`dmz`) | `apigw` (`app`) | `tcp` | `tcp/8000` | `fw-edge -> fw-core -> fw-dc` |
| `cloudgw` (`dmz`) | `cloudctl` (`cldctl`) | `tcp` | `tcp/8443` | `fw-edge -> fw-core -> fw-cloud -> sw-cloud` |
| `cloudgw` (`dmz`) | `cloudmq` (`cldaza`) | `tcp` | `tcp/9000` | `fw-edge -> fw-core -> fw-cloud -> sw-cloud` |
| `logigw` (`dmz`) | `apigw` (`app`) | `tcp` | `tcp/8000` | `fw-edge -> fw-core -> fw-dc` |
| `b2bgw` (`dmz`) | `apigw` (`app`) | `tcp` | `tcp/8000` | `fw-edge -> fw-core -> fw-dc` |
| `b2bgw` (`dmz`) | `paygw` (`ext`) | `tcp` | `tcp/8088` | `fw-edge -> fw-core -> fw-ext` |
| `mailgw` (`dmz`) | `hqoa` (`office`) | `tcp` | `tcp/389` | `fw-edge -> fw-core` |
| `apigw` (`app`) | `xlmall` (`app`) | `tcp` | `tcp/8080` | `same-zone` |
| `apigw` (`app`) | `oms` (`app`) | `tcp` | `tcp/8080` | `same-zone` |
| `apigw` (`app`) | `erp` (`app`) | `tcp` | `tcp/8081` | `same-zone` |
| `oms` (`app`) | `xlmall` (`app`) | `tcp` | `tcp/8080` | `same-zone` |
| `oms` (`app`) | `erp` (`app`) | `tcp` | `tcp/8081` | `same-zone` |
| `oms` (`app`) | `tradedb` (`data`) | `tcp` | `tcp/3306,tcp/6379` | `fw-dc` |
| `oms` (`app`) | `cloudctl` (`cldctl`) | `tcp` | `tcp/8848` | `fw-dc -> fw-core -> fw-cloud -> sw-cloud` |
| `oms` (`app`) | `cloudmq` (`cldaza`) | `tcp` | `tcp/5672,tcp/9000` | `fw-dc -> fw-core -> fw-cloud -> sw-cloud` |
| `oms` (`app`) | `paygw` (`ext`) | `tcp` | `tcp/8088` | `fw-dc -> fw-core -> fw-ext` |
| `oms` (`app`) | `wms` (`rdc`) | `tcp` | `tcp/8082` | `fw-dc -> fw-core -> fw-wan -> mpls-rdc -> fw-rdc -> sw-rdc` |
| `paygw` (`ext`) | `partner` (`pnet`) | `tcp` | `tcp/8441,tcp/8089` | `fw-ext` |
| `paygw` (`ext`) | `oms` (`app`) | `tcp` | `tcp/8080` | `fw-ext -> fw-core -> fw-dc` |
| `partner` (`pnet`) | `paygw` (`ext`) | `tcp` | `tcp/8088` | `fw-ext` |
| `cloudapp` (`cldaza`) | `cloudmq` (`cldaza`) | `tcp` | `tcp/5672` | `same-zone` |
| `cloudapp` (`cldaza`) | `cloudctl` (`cldctl`) | `tcp` | `tcp/8848` | `sw-cloud` |
| `cloudmq` (`cldaza`) | `cloudctl` (`cldctl`) | `tcp` | `tcp/8848` | `sw-cloud` |
| `cloudctl` (`cldctl`) | `waf` (`dmz`) | `tcp` | `tcp/80` | `sw-cloud -> fw-cloud -> fw-core -> fw-edge` |
| `cloudctl` (`cldctl`) | `apigw` (`app`) | `tcp` | `tcp/8000` | `sw-cloud -> fw-cloud -> fw-core -> fw-dc` |
| `cloudctl` (`cldctl`) | `oms` (`app`) | `tcp` | `tcp/8080` | `sw-cloud -> fw-cloud -> fw-core -> fw-dc` |
| `cloudctl` (`cldctl`) | `xlmall` (`app`) | `tcp` | `tcp/8080` | `sw-cloud -> fw-cloud -> fw-core -> fw-dc` |
| `cloudctl` (`cldctl`) | `cloudmq` (`cldaza`) | `tcp` | `tcp/9000` | `sw-cloud` |
| `cloudctl` (`cldctl`) | `cloudapp` (`cldaza`) | `tcp` | `tcp/8092` | `sw-cloud` |
| `cloudctl` (`cldctl`) | `drdb` (`cldazb`) | `tcp` | `tcp/8090` | `sw-cloud -> fw-cloud -> fw-core -> dwdm-dr -> fw-dr` |
| `cloudctl` (`cldctl`) | `wms` (`rdc`) | `tcp` | `tcp/8082` | `sw-cloud -> fw-cloud -> fw-core -> fw-wan -> mpls-rdc -> fw-rdc -> sw-rdc` |
| `cloudctl` (`cldctl`) | `hqoa` (`office`) | `tcp` | `tcp/8085` | `sw-cloud -> fw-cloud -> fw-core` |
| `drdb` (`cldazb`) | `tradedb` (`data`) | `tcp` | `tcp/3306` | `fw-dr -> dwdm-dr -> fw-core -> fw-dc` |
| `drdb` (`cldazb`) | `oms` (`app`) | `tcp` | `tcp/8080` | `fw-dr -> dwdm-dr -> fw-core -> fw-dc` |
| `drdb` (`cldazb`) | `wms` (`rdc`) | `tcp` | `tcp/8082` | `fw-dr -> dwdm-dr -> fw-core -> fw-wan -> mpls-rdc -> fw-rdc -> sw-rdc` |
| `drdb` (`cldazb`) | `cloudmq` (`cldaza`) | `tcp` | `tcp/9000` | `fw-dr -> dwdm-dr -> fw-core -> fw-cloud -> sw-cloud` |
| `drdb` (`cldazb`) | `cloudapp` (`cldaza`) | `tcp` | `tcp/8092` | `fw-dr -> dwdm-dr -> fw-core -> fw-cloud -> sw-cloud` |
| `drdb` (`cldazb`) | `cloudctl` (`cldctl`) | `tcp` | `tcp/8848` | `fw-dr -> dwdm-dr -> fw-core -> fw-cloud -> sw-cloud` |
| `wms` (`rdc`) | `rdcdb` (`rdcdb`) | `tcp` | `tcp/3306,tcp/6379` | `sw-rdc` |
| `wms` (`rdc`) | `wcs` (`iot`) | `tcp` | `tcp/1883,tcp/8086` | `sw-rdc -> fw-whse` |
| `wms` (`rdc`) | `kiosk` (`term`) | `tcp` | `tcp/8084` | `sw-rdc` |
| `wms` (`rdc`) | `cloudmq` (`cldaza`) | `tcp` | `tcp/5672,tcp/9000` | `sw-rdc -> fw-rdc -> mpls-rdc -> fw-wan -> fw-core -> fw-cloud -> sw-cloud` |
| `wms` (`rdc`) | `cloudctl` (`cldctl`) | `tcp` | `tcp/8848` | `sw-rdc -> fw-rdc -> mpls-rdc -> fw-wan -> fw-core -> fw-cloud -> sw-cloud` |
| `wcs` (`iot`) | `wms` (`rdc`) | `tcp` | `tcp/8082` | `fw-whse -> sw-rdc` |
| `wcs` (`iot`) | `rdcdb` (`rdcdb`) | `tcp` | `tcp/6379` | `fw-whse -> sw-rdc` |
| `kiosk` (`term`) | `wms` (`rdc`) | `tcp` | `tcp/8082` | `sw-rdc` |
| `pos` (`store`) | `apigw` (`app`) | `tcp` | `tcp/8000` | `fw-store -> mpls-store -> sw-rdc -> fw-rdc -> mpls-rdc -> fw-wan -> fw-core -> fw-dc` |
| `pos` (`store`) | `erp` (`app`) | `tcp` | `tcp/8081` | `fw-store -> mpls-store -> sw-rdc -> fw-rdc -> mpls-rdc -> fw-wan -> fw-core -> fw-dc` |
| `pos` (`store`) | `wms` (`rdc`) | `tcp` | `tcp/8082` | `fw-store -> mpls-store -> sw-rdc` |
| `bastion` (`ops`) | `mon` (`ops`) | `tcp` | `tcp/9090,tcp/8091` | `same-zone` |
| `hqoa` (`office`) | `mon` (`ops`) | `syslog` | `tcp/514,udp/514` | `fw-core` |
| `mon` (`ops`) | `waf` (`dmz`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-edge` |
| `mon` (`ops`) | `cdn` (`dmz`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-edge` |
| `mon` (`ops`) | `cloudgw` (`dmz`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-edge` |
| `mon` (`ops`) | `logigw` (`dmz`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-edge` |
| `mon` (`ops`) | `b2bgw` (`dmz`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-edge` |
| `mon` (`ops`) | `mailgw` (`dmz`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-edge` |
| `mon` (`ops`) | `apigw` (`app`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-dc` |
| `mon` (`ops`) | `xlmall` (`app`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-dc` |
| `mon` (`ops`) | `oms` (`app`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-dc` |
| `mon` (`ops`) | `erp` (`app`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-dc` |
| `mon` (`ops`) | `tradedb` (`data`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-dc` |
| `mon` (`ops`) | `cloudctl` (`cldctl`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-cloud -> sw-cloud` |
| `mon` (`ops`) | `cloudmq` (`cldaza`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-cloud -> sw-cloud` |
| `mon` (`ops`) | `cloudapp` (`cldaza`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-cloud -> sw-cloud` |
| `mon` (`ops`) | `drdb` (`cldazb`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> dwdm-dr -> fw-dr` |
| `mon` (`ops`) | `paygw` (`ext`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-ext` |
| `mon` (`ops`) | `partner` (`pnet`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-ext` |
| `mon` (`ops`) | `wms` (`rdc`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-wan -> mpls-rdc -> fw-rdc -> sw-rdc` |
| `mon` (`ops`) | `rdcdb` (`rdcdb`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-wan -> mpls-rdc -> fw-rdc -> sw-rdc` |
| `mon` (`ops`) | `kiosk` (`term`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-wan -> mpls-rdc -> fw-rdc -> sw-rdc` |
| `mon` (`ops`) | `wcs` (`iot`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-wan -> mpls-rdc -> fw-rdc -> sw-rdc -> fw-whse` |
| `mon` (`ops`) | `pos` (`store`) | `prometheus-scrape` | `tcp/9100` | `fw-core -> fw-wan -> mpls-rdc -> fw-rdc -> sw-rdc -> mpls-store -> fw-store` |
| `mon` (`ops`) | `hqoa` (`office`) | `prometheus-scrape` | `tcp/9100` | `fw-core` |
| `mon` (`ops`) | `bastion` (`ops`) | `prometheus-scrape` | `tcp/9100` | `same-zone` |
| `waf` (`dmz`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-edge -> fw-core` |
| `xlmall` (`app`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-dc -> fw-core` |
| `oms` (`app`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-dc -> fw-core` |
| `erp` (`app`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-dc -> fw-core` |
| `tradedb` (`data`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-dc -> fw-core` |
| `cloudctl` (`cldctl`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `sw-cloud -> fw-cloud -> fw-core` |
| `cloudmq` (`cldaza`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `sw-cloud -> fw-cloud -> fw-core` |
| `drdb` (`cldazb`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-dr -> dwdm-dr -> fw-core` |
| `paygw` (`ext`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-ext -> fw-core` |
| `wms` (`rdc`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `sw-rdc -> fw-rdc -> mpls-rdc -> fw-wan -> fw-core` |
| `rdcdb` (`rdcdb`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `sw-rdc -> fw-rdc -> mpls-rdc -> fw-wan -> fw-core` |
| `kiosk` (`term`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `sw-rdc -> fw-rdc -> mpls-rdc -> fw-wan -> fw-core` |
| `wcs` (`iot`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-whse -> sw-rdc -> fw-rdc -> mpls-rdc -> fw-wan -> fw-core` |
| `pos` (`store`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-store -> mpls-store -> sw-rdc -> fw-rdc -> mpls-rdc -> fw-wan -> fw-core` |
| `hqoa` (`office`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `mon` (`ops`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `same-zone` |
