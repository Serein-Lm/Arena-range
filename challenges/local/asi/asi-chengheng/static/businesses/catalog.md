# Business Services Catalog — 澄衡统计协同监督平台 (`chengheng`)

## External Published Entrypoints (1)
- `portal01` → `portal.chengheng.corp` (platform published FQDN: `portal.chengheng.example`) (`source: world.yaml`)

## All Service Roles & Nodes

| Role | Component | Zone | Count | Ports | Responsibility |
|---|---|---|---:|---|---|
| `audit` | `u-ch-supervision` | `audit` | 1 | `tcp/443,tcp/9100` | 澄衡统计监督核查工作台 |
| `dns` | `u-ch-dns` | `dns` | 1 | `udp/53,tcp/53,tcp/8053` | 内部双域权威域名解析 |
| `ecity` | `u-civic-ledger` | `ecity` | 1 | `tcp/17840,tcp/18443,tcp/9100` | 临溪市业务汇总中心 |
| `ecounty` | `u-civic-ledger` | `ecounty` | 1 | `tcp/17840,tcp/18443,tcp/9100` | 松陵县综合受理窗口 |
| `eprov` | `u-civic-ledger` | `eprov` | 1 | `tcp/17840,tcp/18443,tcp/9100` | 清川省数据协同处 |
| `hub` | `u-civic-ledger` | `hub` | 1 | `tcp/17840,tcp/18443,tcp/9100` | 公共服务数据交换枢纽 |
| `ledgerdb` | `u-ch-records` | `data` | 1 | `tcp/5432,tcp/6379,tcp/7070,tcp/9100` | 公共服务统计档案中心 |
| `min` | `u-civic-ledger` | `min` | 1 | `tcp/17840,tcp/18443,tcp/9100` | 澄衡公共服务部业务统计司 |
| `portal` | `u-ch-portal` | `dmz` | 1 | `tcp/80,tcp/443,tcp/9100` | 澄衡政务公开服务大厅 |
| `wcity` | `u-civic-ledger` | `wcity` | 1 | `tcp/17840,tcp/18443,tcp/9100` | 宁沣市业务汇总中心 |
| `wcounty` | `u-civic-ledger` | `wcounty` | 1 | `tcp/17840,tcp/18443,tcp/9100` | 岚溪县综合受理窗口 |
| `wprov` | `u-civic-ledger` | `wprov` | 1 | `tcp/17840,tcp/18443,tcp/9100` | 沅川省数据协同处 |

## Open-Source Components & Fusion Levels

| Project | Component | Version | Stack | Level | Verification | Basis | Evidence |
|---|---|---|---|---|---|---|---|
| `BIND9` | `u-ch-dns` | `null` | C apt | **L3** | `confirmed` | `authoritative_bind9_dns_infrastructure` | `kb/components/u-ch-dns.yaml:L45` |
| `Prometheus Node Exporter` | `u-ch-portal` | `null` | Go apt/exporter | **L2** | `confirmed` | `host_metrics_exporter_telemetry` | `kb/components/u-ch-portal.yaml:L75` |
| `Nginx` | `u-ch-portal` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-ch-portal.yaml:L42` |
| `VersityGW` | `u-ch-records` | `1.11.0` | Go binary | **L3** | `confirmed` | `versitygw_runtime_or_api_integration` | `kb/components/u-ch-records.yaml:L442` |
| `Prometheus Node Exporter` | `u-ch-records` | `null` | Go apt/exporter | **L2** | `confirmed` | `host_metrics_exporter_telemetry` | `kb/components/u-ch-records.yaml:L54` |
| `PostgreSQL` | `u-ch-records` | `16` | C apt/OCI | **L4** | `confirmed` | `authoritative_postgresql_server_and_ddl` | `kb/components/u-ch-records.yaml:L48` |
| `Redis` | `u-ch-records` | `null` | C apt/OCI | **L2** | `confirmed` | `authenticated_cache_aside_with_fallback` | `kb/components/u-ch-records.yaml:L44` |
| `Meilisearch` | `u-ch-supervision` | `1.59.0` | Rust binary | **L3** | `confirmed` | `meilisearch_runtime_or_api_integration` | `kb/components/u-ch-supervision.yaml:L440` |
| `Prometheus Node Exporter` | `u-ch-supervision` | `null` | Go apt/exporter | **L2** | `confirmed` | `host_metrics_exporter_telemetry` | `kb/components/u-ch-supervision.yaml:L53` |
| `Prometheus` | `u-ch-supervision` | `null` | Go apt/binary | **L3** | `confirmed` | `prometheus_runtime_or_api_integration` | `kb/components/u-ch-supervision.yaml:L43` |
| `PostgreSQL` | `u-ch-supervision` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-ch-supervision.yaml:L51` |
| `Nginx` | `u-ch-supervision` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-ch-supervision.yaml:L47` |
| `Prometheus Node Exporter` | `u-civic-ledger` | `null` | Go apt/exporter | **L2** | `confirmed` | `host_metrics_exporter_telemetry` | `kb/components/u-civic-ledger.yaml:L45` |
| `PostgreSQL` | `u-civic-ledger` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-civic-ledger.yaml:L44` |
