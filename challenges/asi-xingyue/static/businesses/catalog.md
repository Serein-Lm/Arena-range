# Business Services Catalog — 星悦互动内容电商与创作者平台 (`xingyue`)

## External Published Entrypoints (1)
- `edge` → `social.xingyue.corp` (platform published FQDN: `social.xingyue.example`) (`source: pattern.role`)

## All Service Roles & Nodes

| Role | Component | Zone | Count | Ports | Responsibility |
|---|---|---|---:|---|---|
| `app` | `u-xingyue-app` | `app` | 1 | `tcp/8080` | 社区互动与商城 |
| `creator` | `u-xingyue-creator` | `creator` | 1 | `tcp/3002` | 创作者工作室 |
| `db` | `u-xingyue-db` | `data` | 1 | `tcp/5432,tcp/6379` | 业务账本与会话 |
| `dns` | `u-xingyue-dns` | `ops` | 1 | `tcp/8053,tcp/53,udp/53` | 内部权威域名服务 |
| `edge` | `u-xingyue-edge` | `dmz` | 1 | `tcp/80,tcp/443` | 三站点接入网关 |
| `media` | `u-xingyue-media` | `media` | 1 | `tcp/8090,tcp/7700,tcp/7070` | 素材与目录检索 |
| `mid` | `u-xingyue-mid` | `mid` | 1 | `tcp/7001` | 订单履约与分佣 |
| `oa` | `u-xingyue-oa` | `office` | 1 | `tcp/7003` | 运营审核中心 |
| `vault` | `u-xingyue-vault` | `vault` | 1 | `tcp/7004` | 资金清结算 |

## Open-Source Components & Fusion Levels

| Project | Component | Version | Stack | Level | Verification | Basis | Evidence |
|---|---|---|---|---|---|---|---|
| `PostgreSQL` | `u-xingyue-app` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-xingyue-app.yaml:L42` |
| `Redis` | `u-xingyue-app` | `null` | C apt/OCI | **L2** | `static_inferred` | `redis_client_optional_cache` | `kb/components/u-xingyue-app.yaml:L44` |
| `PostgreSQL` | `u-xingyue-creator` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-xingyue-creator.yaml:L42` |
| `Redis` | `u-xingyue-creator` | `null` | C apt/OCI | **L2** | `static_inferred` | `redis_client_optional_cache` | `kb/components/u-xingyue-creator.yaml:L44` |
| `PostgreSQL` | `u-xingyue-db` | `16` | C apt/OCI | **L4** | `confirmed` | `authoritative_postgresql_server_and_ddl` | `kb/components/u-xingyue-db.yaml:L45` |
| `Redis` | `u-xingyue-db` | `null` | C apt/OCI | **L2** | `confirmed` | `redis_server_auxiliary_cache` | `kb/components/u-xingyue-db.yaml:L41` |
| `BIND9` | `u-xingyue-dns` | `null` | C apt | **L3** | `confirmed` | `authoritative_bind9_dns_infrastructure` | `kb/components/u-xingyue-dns.yaml:L45` |
| `Nginx` | `u-xingyue-edge` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xingyue-edge.yaml:L40` |
| `Meilisearch` | `u-xingyue-media` | `1.59.0` | Rust binary | **L3** | `confirmed` | `meilisearch_runtime_or_api_integration` | `kb/components/u-xingyue-media.yaml:L298` |
| `VersityGW` | `u-xingyue-media` | `1.11.0` | Go binary | **L3** | `confirmed` | `versitygw_runtime_or_api_integration` | `kb/components/u-xingyue-media.yaml:L299` |
| `PostgreSQL` | `u-xingyue-mid` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-xingyue-mid.yaml:L42` |
| `PostgreSQL` | `u-xingyue-oa` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-xingyue-oa.yaml:L42` |
| `PostgreSQL` | `u-xingyue-vault` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-xingyue-vault.yaml:L42` |
