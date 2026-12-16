# Business Services Catalog — 山雀生活社区平台 (`shanque`)

## External Published Entrypoints (3)
- `ads01` → `ads.shanque.corp` (platform published FQDN: `ads.shanque.example`) (`source: world.yaml`)
- `edge01` → `www.shanque.corp` (platform published FQDN: `www.shanque.example`) (`source: world.yaml`)
- `shop01` → `shop.shanque.corp` (platform published FQDN: `shop.shanque.example`) (`source: world.yaml`)

## All Service Roles & Nodes

| Role | Component | Zone | Count | Ports | Responsibility |
|---|---|---|---:|---|---|
| `ads` | `u-shanque-ads` | `ads` | 1 | `tcp/443,tcp/8443` | 商业推广与投放 |
| `core` | `u-shanque-core` | `private` | 1 | `tcp/443` | 临澜自建云协作与审核 |
| `dns` | `u-shanque-dns` | `names` | 1 | `tcp/53,udp/53` | 企业权威名称服务 |
| `east` | `u-shanque-east` | `east` | 1 | `tcp/443` | 临澜公有云内容主站 |
| `edge` | `u-shanque-edge` | `edge` | 1 | `tcp/443,tcp/53,udp/53` | 社区公众接入 |
| `edit` | `u-shanque-edit` | `editnet` | 1 | `` | 云原选题编辑席 |
| `partner` | `u-shanque-partner` | `partnet` | 1 | `` | 星川城市合作席 |
| `pg` | `u-shanque-pg` | `datadb` | 1 | `tcp/5432` | 商业业务 PostgreSQL |
| `review` | `u-shanque-review` | `revnet` | 1 | `` | 临澜内容审核席 |
| `shop` | `u-shanque-shop` | `shop` | 1 | `tcp/443` | 山雀市集商家与交易 |
| `tunnel` | `u-shanque-tunnel` | `private` | 1 | `udp/51820` | 私有云 WireGuard 对端 |
| `visitor` | `u-shanque-visitor` | `access` | 1 | `` | 社区创作者与读者终端 |
| `vpneast` | `u-shanque-vpneast` | `east` | 1 | `udp/51820` | 澜海区公有云 WireGuard 对端 |
| `west` | `u-shanque-west` | `west` | 1 | `tcp/443` | 碧湾公有云读副本 |

## Open-Source Components & Fusion Levels

| Project | Component | Version | Stack | Level | Verification | Basis | Evidence |
|---|---|---|---|---|---|---|---|
| `PostgreSQL` | `u-shanque-ads` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-shanque-ads.yaml:L229` |
| `Nginx` | `u-shanque-edge` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-shanque-edge.yaml:L704` |
| `PostgreSQL` | `u-shanque-pg` | `null` | C apt/OCI | **L3** | `confirmed` | `postgresql_server_service` | `kb/components/u-shanque-pg.yaml:L129` |
| `PostgreSQL` | `u-shanque-shop` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-shanque-shop.yaml:L229` |
| `WireGuard` | `u-shanque-tunnel` | `null` | Linux kernel/apt | **L2** | `static_inferred` | `protocol_or_client_integration` | `kb/components/u-shanque-tunnel.yaml:L196` |
| `WireGuard` | `u-shanque-vpneast` | `null` | Linux kernel/apt | **L2** | `static_inferred` | `protocol_or_client_integration` | `kb/components/u-shanque-vpneast.yaml:L196` |
