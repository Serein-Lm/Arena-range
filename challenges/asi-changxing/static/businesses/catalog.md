# Business Services Catalog — 畅行智联实时调度与企业计费平台 (`changxing`)

## External Published Entrypoints (1)
- `edge` → `ride.changxing.corp` (platform published FQDN: `ride.changxing.example`) (`source: pattern.role`)

## All Service Roles & Nodes

| Role | Component | Zone | Count | Ports | Responsibility |
|---|---|---|---:|---|---|
| `app` | `u-changxing-app` | `app` | 1 | `tcp/8080` | 出行与企业用车门户 |
| `bill` | `u-changxing-bill` | `billing` | 1 | `tcp/8084` | 企业计费与开票 |
| `dns` | `u-changxing-dns` | `ops` | 1 | `udp/53,tcp/53,tcp/8053` | 内部权威域名解析 |
| `docs` | `u-changxing-docs` | `docs` | 1 | `tcp/8093` | 证照与电子凭证档案 |
| `edge` | `u-changxing-edge` | `dmz` | 1 | `tcp/80` | 三端接入网关 |
| `geo` | `u-changxing-geo` | `geo` | 1 | `tcp/8083` | 车辆定位与在线运力 |
| `geodb` | `u-changxing-geodb` | `geodb` | 1 | `tcp/5432` | 调度与行程事实库 |
| `mid` | `u-changxing-mid` | `mid` | 1 | `tcp/8081` | 行程调度中台 |
| `oa` | `u-changxing-oa` | `office` | 1 | `tcp/8103` | 企业授信审批 |
| `opsmon` | `u-changxing-opsmon` | `opsmon` | 1 | `tcp/9090,tcp/3000` | 调度计费监控 |
| `vault` | `u-changxing-vault` | `vault` | 1 | `tcp/8082` | 收款核销与托管 |

## Open-Source Components & Fusion Levels

| Project | Component | Version | Stack | Level | Verification | Basis | Evidence |
|---|---|---|---|---|---|---|---|
| `MySQL` | `u-changxing-bill` | `null` | C++ apt/OCI | **L4** | `confirmed` | `authoritative_mysql_server_and_ddl` | `kb/components/u-changxing-bill.yaml:L45` |
| `BIND9` | `u-changxing-dns` | `null` | C apt | **L3** | `confirmed` | `authoritative_bind9_dns_infrastructure` | `kb/components/u-changxing-dns.yaml:L30` |
| `VersityGW` | `u-changxing-docs` | `1.11.0` | Go binary | **L3** | `confirmed` | `versitygw_runtime_or_api_integration` | `kb/components/u-changxing-docs.yaml:L73` |
| `Nginx` | `u-changxing-edge` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-changxing-edge.yaml:L39` |
| `Redis` | `u-changxing-geo` | `null` | C apt/OCI | **L3** | `confirmed` | `redis_primary_runtime_state` | `kb/components/u-changxing-geo.yaml:L38` |
| `PostgreSQL` | `u-changxing-geodb` | `16` | C apt/OCI | **L4** | `confirmed` | `authoritative_postgresql_server_and_ddl` | `kb/components/u-changxing-geodb.yaml:L30` |
| `PostgreSQL` | `u-changxing-mid` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-changxing-mid.yaml:L30` |
| `Grafana` | `u-changxing-opsmon` | `11.1.0` | Go/TS binary/OCI | **L3** | `confirmed` | `grafana_runtime_or_api_integration` | `kb/components/u-changxing-opsmon.yaml:L49` |
| `Prometheus` | `u-changxing-opsmon` | `null` | Go apt/binary | **L3** | `confirmed` | `prometheus_runtime_or_api_integration` | `kb/components/u-changxing-opsmon.yaml:L30` |
