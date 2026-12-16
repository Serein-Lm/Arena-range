# Business Services Catalog — 海盛证券核心交易与风控清算平台 (`haisheng`)

## External Published Entrypoints (1)
- `edge` → `portal.haisheng.corp` (platform published FQDN: `portal.haisheng.example`) (`source: pattern.role`)

## All Service Roles & Nodes

| Role | Component | Zone | Count | Ports | Responsibility |
|---|---|---|---:|---|---|
| `app` | `u-haisheng-app` | `app` | 1 | `tcp/8080` | 客户交易开户及研报门户 |
| `archive` | `u-haisheng-archive` | `archive` | 1 | `tcp/8091` | 开户材料、研究与清算档案 |
| `dns` | `u-haisheng-dns` | `ops` | 1 | `udp/53,tcp/53,tcp/8053` | 内部双域权威解析 |
| `edge` | `u-haisheng-edge` | `dmz` | 1 | `tcp/80,tcp/443` | 机构接入与委托签名门户 |
| `ledgerdb` | `u-haisheng-ledgerdb` | `ledger` | 1 | `tcp/5432` | 证券资金持仓及清算总账 |
| `market` | `u-haisheng-market` | `market` | 1 | `tcp/8082` | 实时行情与盘前风控缓存 |
| `mid` | `u-haisheng-mid` | `mid` | 1 | `tcp/9001` | 交易撮合及清结算 |
| `oa` | `u-haisheng-oa` | `office` | 1 | `tcp/9003` | 合规审批及清算核验 |
| `policy` | `u-haisheng-policy` | `policy` | 1 | `tcp/8092,tcp/3000` | 风控策略版本与发布审核 |
| `vault` | `u-haisheng-vault` | `vault` | 1 | `tcp/9004` | 独立资金托管回执 |

## Open-Source Components & Fusion Levels

| Project | Component | Version | Stack | Level | Verification | Basis | Evidence |
|---|---|---|---|---|---|---|---|
| `PostgreSQL` | `u-haisheng-app` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-haisheng-app.yaml:L43` |
| `VersityGW` | `u-haisheng-archive` | `1.11.0` | Go binary | **L3** | `confirmed` | `versitygw_runtime_or_api_integration` | `kb/components/u-haisheng-archive.yaml:L285` |
| `PostgreSQL` | `u-haisheng-archive` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-haisheng-archive.yaml:L43` |
| `BIND9` | `u-haisheng-dns` | `null` | C apt | **L3** | `confirmed` | `authoritative_bind9_dns_infrastructure` | `kb/components/u-haisheng-dns.yaml:L46` |
| `Nginx` | `u-haisheng-edge` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-haisheng-edge.yaml:L40` |
| `PostgreSQL` | `u-haisheng-ledgerdb` | `16` | C apt/OCI | **L4** | `confirmed` | `authoritative_postgresql_server_and_ddl` | `kb/components/u-haisheng-ledgerdb.yaml:L43` |
| `Redis` | `u-haisheng-market` | `null` | C apt/OCI | **L3** | `confirmed` | `redis_primary_runtime_state` | `kb/components/u-haisheng-market.yaml:L44` |
| `PostgreSQL` | `u-haisheng-mid` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-haisheng-mid.yaml:L43` |
| `PostgreSQL` | `u-haisheng-oa` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-haisheng-oa.yaml:L43` |
| `Gitea` | `u-haisheng-policy` | `1.23.1` | Go binary/OCI | **L3** | `confirmed` | `gitea_runtime_or_api_integration` | `kb/components/u-haisheng-policy.yaml:L339` |
| `PostgreSQL` | `u-haisheng-vault` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-haisheng-vault.yaml:L43` |
