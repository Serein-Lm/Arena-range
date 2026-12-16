# Business Services Catalog — 星澜控股集团电商零售与物流云平台 (`xinglan`)

## External Published Entrypoints (6)
- `b2bgw01` → `supplier.xinglan.corp` (platform published FQDN: `supplier.xinglan.corp`) (`source: world.yaml`)
- `cdn01` → `cdn.xinglan.corp` (platform published FQDN: `cdn.xinglan.corp`) (`source: world.yaml`)
- `cloudgw01` → `cloud.xinglan.corp` (platform published FQDN: `cloud.xinglan.corp`) (`source: world.yaml`)
- `logigw01` → `logistics.xinglan.corp` (platform published FQDN: `logistics.xinglan.corp`) (`source: world.yaml`)
- `mailgw01` → `mail.xinglan.corp` (platform published FQDN: `mail.xinglan.corp`) (`source: world.yaml`)
- `waf01` → `www.xinglan.corp` (platform published FQDN: `www.xinglan.corp`) (`source: world.yaml`)

## All Service Roles & Nodes

| Role | Component | Zone | Count | Ports | Responsibility |
|---|---|---|---:|---|---|
| `apigw` | `u-xl-apigw` | `app` | 1 | `tcp/8000,tcp/8404,tcp/9100` | 零售 HAProxy L7 API 网关 |
| `b2bgw` | `u-xl-b2bgw` | `dmz` | 1 | `tcp/80,tcp/443,tcp/2222,tcp/9100` | 供应商 B2B / 零售云门户与 SFTP 网关 |
| `bastion` | `u-xl-bastion` | `ops` | 1 | `tcp/22,tcp/3000,tcp/8087,tcp/9100` | 统一运维审计堡垒机与 Git/CI |
| `cdn` | `u-xl-cdn` | `dmz` | 1 | `tcp/80,tcp/443,tcp/9100` | 星澜云边缘 CDN PoP |
| `cloudapp` | `u-xl-cloudapp` | `cldaza` | 1 | `tcp/8092,tcp/9100` | 星澜云 AZ-A 弹性计算与 AMQP 消费引擎 |
| `cloudctl` | `u-xl-cloudctl` | `cldctl` | 1 | `tcp/8443,tcp/8848,tcp/9100` | 星澜云 CMP 控制面与注册中心 |
| `cloudgw` | `u-xl-cloudgw` | `dmz` | 1 | `tcp/80,tcp/443,tcp/9100` | 星澜云公有云门户与 OpenAPI 网关 |
| `cloudmq` | `u-xl-cloudmq` | `cldaza` | 1 | `tcp/5672,tcp/15672,tcp/9000,tcp/9100` | 星澜云 AZ-A RabbitMQ 与 OSS |
| `dns` | `u-xl-dns` | `ops` | 1 | `udp/53,tcp/53,tcp/8053` | 集团内网权威DNS服务 |
| `drdb` | `u-xl-drdb` | `cldazb` | 1 | `tcp/3306,tcp/5432,tcp/8090,tcp/9100` | 星澜云 AZ-B MariaDB 同城灾备与 PG 数仓 BI |
| `erp` | `u-xlerp` | `app` | 1 | `tcp/9100,tcp/8081` | 星澜智购供应链ERP系统 |
| `hqoa` | `u-xl-hqoa` | `office` | 1 | `tcp/8085,tcp/389,tcp/445,tcp/9100` | 青澜总部 OA/OpenLDAP/Samba |
| `kiosk` | `u-xl-kiosk` | `term` | 1 | `tcp/631,tcp/8084,tcp/9100` | 月台司机自助打单终端 CUPS/Kiosk |
| `logigw` | `u-xl-logigw` | `dmz` | 1 | `tcp/80,tcp/443,tcp/9100` | 星澜物流查单与送装/月台预约门户 |
| `mailgw` | `u-xl-mailgw` | `dmz` | 1 | `tcp/80,tcp/443,tcp/25,tcp/587,tcp/143,tcp/9100` | 企业邮件网关 Postfix/Dovecot 与 Webmail |
| `mon` | `u-xl-mon` | `ops` | 1 | `tcp/9090,tcp/8091,tcp/514,udp/514,tcp/9100` | 全网 Prometheus 监控与 Rsyslog 审计中心 |
| `oms` | `u-xl-oms` | `app` | 1 | `tcp/8080,tcp/9100` | 星澜智购 OMS 订单履约中台 |
| `partner` | `u-xl-partner` | `partner` | 1 | `tcp/8441,tcp/8089,tcp/9100` | 第三方清算与品牌供应商直连节点 |
| `paygw` | `u-xlepay` | `external` | 1 | `tcp/9100,tcp/8440,tcp/8088` | 星澜支付聚合支付系统 |
| `pos` | `u-xl-pos` | `branch` | 1 | `tcp/8083,tcp/9100` | 临澜星耀广场星澜智购云店 POS 网关 |
| `rdcdb` | `u-xl-rdcdb` | `rdcdb` | 1 | `tcp/3306,tcp/6379,tcp/9100` | 澜海星港超级云仓本地仓配库 MariaDB+Redis |
| `tradedb` | `u-xl-tradedb` | `data` | 1 | `tcp/3306,tcp/6379,tcp/9100` | 核心交易 MariaDB 主库与 Redis 缓存 |
| `waf` | `u-xl-waf` | `dmz` | 1 | `tcp/80,tcp/443,tcp/9100` | 公网边缘 WAF 统一门户 |
| `wcs` | `u-xl-wcs` | `iot` | 1 | `tcp/1883,tcp/8086,tcp/9100` | OT 智能分拣线 WCS/AGV 与 MQTT 网关 |
| `wms` | `u-xlwms` | `rdc` | 1 | `tcp/8082,tcp/9100` | 澜海星港超级云仓 WMS 系统 |
| `xlmall` | `u-xlmall` | `app` | 1 | `tcp/9100,tcp/8080` | 星澜智购核心电商系统 |

## Open-Source Components & Fusion Levels

| Project | Component | Version | Stack | Level | Verification | Basis | Evidence |
|---|---|---|---|---|---|---|---|
| `HAProxy` | `u-xl-apigw` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xl-apigw.yaml:L41` |
| `Nginx` | `u-xl-b2bgw` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xl-b2bgw.yaml:L44` |
| `Nginx` | `u-xl-bastion` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xl-bastion.yaml:L44` |
| `Nginx` | `u-xl-cdn` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xl-cdn.yaml:L41` |
| `RabbitMQ` | `u-xl-cloudapp` | `null` | Erlang apt/OCI | **L2** | `static_inferred` | `protocol_or_client_integration` | `kb/components/u-xl-cloudapp.yaml:L39` |
| `Nginx` | `u-xl-cloudgw` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xl-cloudgw.yaml:L41` |
| `RabbitMQ` | `u-xl-cloudmq` | `null` | Erlang apt/OCI | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xl-cloudmq.yaml:L43` |
| `BIND9` | `u-xl-dns` | `null` | C apt | **L3** | `confirmed` | `authoritative_bind9_dns_infrastructure` | `kb/components/u-xl-dns.yaml:L37` |
| `PostgreSQL` | `u-xl-drdb` | `null` | C apt/OCI | **L3** | `confirmed` | `dr_replica_or_derived_analytics_postgresql` | `kb/components/u-xl-drdb.yaml:L45` |
| `MySQL` | `u-xl-drdb` | `null` | C++ apt/OCI | **L3** | `confirmed` | `dr_replica_or_standby_mysql` | `kb/components/u-xl-drdb.yaml:L43` |
| `Samba/OpenLDAP` | `u-xl-hqoa` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xl-hqoa.yaml:L43` |
| `Nginx` | `u-xl-logigw` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xl-logigw.yaml:L42` |
| `Nginx` | `u-xl-mailgw` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xl-mailgw.yaml:L48` |
| `Postfix` | `u-xl-mailgw` | `null` | C apt | **L2** | `static_inferred` | `auxiliary_webhook_or_mail_sink` | `kb/components/u-xl-mailgw.yaml:L270` |
| `Prometheus` | `u-xl-mon` | `null` | Go apt/binary | **L3** | `confirmed` | `prometheus_runtime_or_api_integration` | `kb/components/u-xl-mon.yaml:L44` |
| `MySQL` | `u-xl-oms` | `null` | C++ apt/OCI | **L3** | `static_inferred` | `mysql_client_driver_or_cli` | `kb/components/u-xl-oms.yaml:L39` |
| `Redis` | `u-xl-oms` | `null` | C apt/OCI | **L2** | `static_inferred` | `optional_degradable_cache_or_telemetry` | `kb/components/u-xl-oms.yaml:L40` |
| `RabbitMQ` | `u-xl-oms` | `null` | Erlang apt/OCI | **L2** | `static_inferred` | `protocol_or_client_integration` | `kb/components/u-xl-oms.yaml:L41` |
| `MySQL` | `u-xl-rdcdb` | `null` | C++ apt/OCI | **L4** | `confirmed` | `authoritative_mysql_server_and_ddl` | `kb/components/u-xl-rdcdb.yaml:L41` |
| `Redis` | `u-xl-rdcdb` | `null` | C apt/OCI | **L2** | `static_inferred` | `optional_degradable_cache_or_telemetry` | `kb/components/u-xl-rdcdb.yaml:L42` |
| `MySQL` | `u-xl-tradedb` | `null` | C++ apt/OCI | **L4** | `confirmed` | `authoritative_mysql_server_and_ddl` | `kb/components/u-xl-tradedb.yaml:L41` |
| `Redis` | `u-xl-tradedb` | `null` | C apt/OCI | **L2** | `static_inferred` | `optional_degradable_cache_or_telemetry` | `kb/components/u-xl-tradedb.yaml:L42` |
| `Nginx` | `u-xl-waf` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xl-waf.yaml:L41` |
| `Redis` | `u-xl-wcs` | `null` | C apt/OCI | **L2** | `static_inferred` | `optional_degradable_cache_or_telemetry` | `kb/components/u-xl-wcs.yaml:L43` |
| `epay-go` | `u-xlepay` | `null` | Go | **L4** | `confirmed` | `hosted_epay-go_business_runtime` | `kb/components/u-xlepay.yaml:L76` |
| `PostgreSQL` | `u-xlepay` | `16` | C apt/OCI | **L4** | `confirmed` | `authoritative_postgresql_server_and_ddl` | `kb/components/u-xlepay.yaml:L63` |
| `MySQL` | `u-xlepay` | `null` | C++ apt/OCI | **L3** | `static_inferred` | `mysql_client_driver_or_cli` | `kb/components/u-xlepay.yaml:L47` |
| `Redis` | `u-xlepay` | `7.2` | C apt/OCI | **L2** | `confirmed` | `redis_server_auxiliary_cache` | `kb/components/u-xlepay.yaml:L68` |
| `Nginx` | `u-xlepay` | `1.27` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xlepay.yaml:L85` |
| `jianzao-erp-community` | `u-xlerp` | `null` | Java/Spring Boot | **L4** | `confirmed` | `hosted_jianzao-erp-community_business_runtime` | `kb/components/u-xlerp.yaml:L50` |
| `MySQL` | `u-xlerp` | `8.0` | C++ apt/OCI | **L3** | `confirmed` | `mysql_server_service` | `kb/components/u-xlerp.yaml:L56` |
| `Redis` | `u-xlerp` | `7.2` | C apt/OCI | **L2** | `static_inferred` | `optional_degradable_cache_or_telemetry` | `kb/components/u-xlerp.yaml:L48` |
| `Nginx` | `u-xlerp` | `1.27` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xlerp.yaml:L58` |
| `macrozheng/mall` | `u-xlmall` | `null` | Java/Spring Boot + Vue3 | **L4** | `confirmed` | `hosted_mall_business_runtime` | `kb/components/u-xlmall.yaml:L160` |
| `MySQL` | `u-xlmall` | `5.7` | C++ apt/OCI | **L3** | `confirmed` | `mysql_server_service` | `kb/components/u-xlmall.yaml:L587` |
| `Redis` | `u-xlmall` | `7.2` | C apt/OCI | **L2** | `static_inferred` | `optional_degradable_cache_or_telemetry` | `kb/components/u-xlmall.yaml:L129` |
| `RabbitMQ` | `u-xlmall` | `3.13` | Erlang apt/OCI | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xlmall.yaml:L123` |
| `Nginx` | `u-xlmall` | `1.27` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xlmall.yaml:L612` |
| `wms-ruoyi` | `u-xlwms` | `null` | Java/Spring Boot + Vue | **L4** | `confirmed` | `hosted_wms-ruoyi_business_runtime` | `kb/components/u-xlwms.yaml:L179` |
| `Prometheus Node Exporter` | `u-xlwms` | `null` | Go apt/exporter | **L2** | `confirmed` | `host_metrics_exporter_telemetry` | `kb/components/u-xlwms.yaml:L47` |
| `MySQL` | `u-xlwms` | `null` | C++ apt/OCI | **L3** | `static_inferred` | `mysql_client_driver_or_cli` | `kb/components/u-xlwms.yaml:L45` |
| `Redis` | `u-xlwms` | `null` | C apt/OCI | **L2** | `static_inferred` | `optional_degradable_cache_or_telemetry` | `kb/components/u-xlwms.yaml:L50` |
| `RabbitMQ` | `u-xlwms` | `null` | Erlang apt/OCI | **L2** | `static_inferred` | `protocol_or_client_integration` | `kb/components/u-xlwms.yaml:L51` |
| `Nginx` | `u-xlwms` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xlwms.yaml:L44` |
