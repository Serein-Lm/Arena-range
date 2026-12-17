# Business Services Catalog — 星驰智能汽车企业平台 (`xingchi`)

## External Published Entrypoints (1)
- `edge01` → `www.xingchiauto.corp` (platform published FQDN: `www.xingchiauto.example`) (`source: world.yaml`)

## All Service Roles & Nodes

| Role | Component | Zone | Count | Ports | Responsibility |
|---|---|---|---:|---|---|
| `apppx` | `u-xcapppx` | `app` | 1 | `tcp/80` | 应用反向代理 |
| `boss` | `docker-host` | `corp` | 1 | `` | 运营管理宿主 |
| `bossenv` | `u-xcboss` | `None` | 1 | `tcp/8081,tcp/6379` | 运营后台与缓存 |
| `dns` | `u-xcdns` | `obs` | 1 | `udp/53,tcp/53,tcp/8053` | 企业内网权威DNS服务 |
| `edge` | `u-xcedge` | `dmz` | 1 | `tcp/80,tcp/443` | 统一边缘入口 |
| `fty` | `docker-host` | `supply` | 1 | `` | 制造执行宿主 |
| `ftyenv` | `u-xcfty` | `None` | 1 | `tcp/8112` | 工厂智造与供应链库 |
| `idhub` | `docker-host` | `life` | 1 | `` | 统一身份宿主 |
| `idhubenv` | `u-xcidhub` | `None` | 1 | `tcp/8101,tcp/3306` | 统一身份与账户库 |
| `oa` | `docker-host` | `corp` | 1 | `` | 办公合规宿主 |
| `oaenv` | `u-xcoa` | `None` | 1 | `tcp/8120,tcp/5432` | 安全培训、审批与合同管理 |
| `obs` | `docker-host` | `obs` | 1 | `` | 可观测性宿主 |
| `obsenv` | `u-xcobs` | `None` | 1 | `tcp/3001,tcp/3000,tcp/3100` | 监控、日志与代码托管 |
| `portal` | `docker-host` | `life` | 1 | `` | 车主门户宿主 |
| `portalenv` | `u-xcportal` | `None` | 1 | `tcp/80` | 车主社区、商城与试驾 |
| `yht` | `docker-host` | `supply` | 1 | `` | 供应商协同宿主 |
| `yhtenv` | `u-xcyht` | `None` | 1 | `tcp/8080` | 友互通供应商工作台 |

## Open-Source Components & Fusion Levels

| Project | Component | Version | Stack | Level | Verification | Basis | Evidence |
|---|---|---|---|---|---|---|---|
| `Nginx` | `u-xcapppx` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xcapppx.yaml:L18` |
| `PostgreSQL` | `u-xcboss` | `null` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-xcboss.yaml:L91` |
| `Redis` | `u-xcboss` | `7` | C apt/OCI | **L3** | `confirmed` | `redis_primary_runtime_state` | `kb/components/u-xcboss.yaml:L74` |
| `BIND9` | `u-xcdns` | `null` | C apt | **L3** | `confirmed` | `authoritative_bind9_dns_infrastructure` | `kb/components/u-xcdns.yaml:L30` |
| `Nginx` | `u-xcedge` | `null` | C apt | **L3** | `confirmed` | `authoritative_infrastructure_service` | `kb/components/u-xcedge.yaml:L18` |
| `MySQL` | `u-xcfty` | `8.0` | C++ apt/OCI | **L4** | `confirmed` | `authoritative_mysql_server_and_ddl` | `kb/components/u-xcfty.yaml:L59` |
| `MySQL` | `u-xcidhub` | `8.0` | C++ apt/OCI | **L4** | `confirmed` | `authoritative_mysql_server_and_ddl` | `kb/components/u-xcidhub.yaml:L56` |
| `PostgreSQL` | `u-xcoa` | `16` | C apt/OCI | **L3** | `static_inferred` | `postgresql_client_driver_or_cli` | `kb/components/u-xcoa.yaml:L59` |
| `Redis` | `u-xcoa` | `null` | C apt/OCI | **L3** | `static_inferred` | `redis_client_runtime_integration` | `kb/components/u-xcoa.yaml:L51` |
| `Gitea` | `u-xcobs` | `1.23.1` | Go binary/OCI | **L3** | `confirmed` | `gitea_runtime_or_api_integration` | `kb/components/u-xcobs.yaml:L64` |
| `Grafana` | `u-xcobs` | `11.1.0` | Go/TS binary/OCI | **L3** | `confirmed` | `grafana_runtime_or_api_integration` | `kb/components/u-xcobs.yaml:L112` |
| `Loki` | `u-xcobs` | `2.9.10` | Go OCI | **L3** | `confirmed` | `loki_runtime_or_api_integration` | `kb/components/u-xcobs.yaml:L134` |
| `MySQL` | `u-xcportal` | `null` | C++ apt/OCI | **L3** | `static_inferred` | `mysql_client_driver_or_cli` | `kb/components/u-xcportal.yaml:L860` |
