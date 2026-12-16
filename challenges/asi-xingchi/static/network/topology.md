# Network Architecture & Firewall Depth — 星驰智能汽车企业平台 (`xingchi`)

## Network Zones & Subnet Reconciliation (11 Declared Zones)

> Declared subnets come from `kb/networks/*.yaml`; live platform subnets are dynamically allocated by ASI per version and archived verbatim in `raw/platform_receipts/xingchi/version_topology.json`.

| Zone | Role | Declared Subnet | Live Platform Subnet | Live GW | Title |
|---|---|---|---|---|---|
| `inet` | `internet` | `203.0.113.0/24` | `192.0.2.0/24` | `192.0.2.2` | 外部互联网接入区 |
| `dmz` | `dmz` | `10.40.10.0/24` | `10.173.163.0/24` | `10.173.163.1` | 边界边缘接入区 |
| `transit` | `transit` | `10.40.11.0/24` | `10.173.249.0/24` | `10.173.249.2` | 边界核心互联段 |
| `suptr` | `suptr` | `10.40.12.0/24` | `10.173.13.0/24` | `10.173.13.1` | 供应链隔离互联段 |
| `corptr` | `corptr` | `10.40.13.0/24` | `10.173.106.0/24` | `10.173.106.1` | 办公运营隔离互联段 |
| `app` | `app` | `10.40.20.0/24` | `10.173.254.0/24` | `10.173.254.1` | 应用反向代理区 |
| `life` | `life` | `10.40.30.0/24` | `10.173.57.0/24` | `10.173.57.1` | 车主生态与统一身份区 |
| `supply` | `supply` | `10.40.40.0/24` | `10.173.20.0/24` | `10.173.20.1` | 供应链与制造执行区 |
| `corp` | `corp` | `10.40.50.0/24` | `10.173.14.0/24` | `10.173.14.1` | 运营管理与办公合规区 |
| `obs` | `obs` | `10.40.60.0/24` | `10.173.33.0/24` | `10.173.33.1` | 可观测性、审计与内网 DNS 区 |
| `mgmt` | `mgmt` | `10.10.99.0/24` | `-` | `-` | 运维管理区 |

## Network Devices (5 total, 4 firewalls/gateways)

| Device | Component | Attached Zones | Title |
|---|---|---|---|
| `isp01` | `isp-router` | `inet` |  |
| `fw-edge` | `edge-firewall` | `inet, dmz, transit` |  |
| `fw-core` | `core-firewall` | `transit, app, life, suptr, corptr, obs, mgmt` |  |
| `fw-supply` | `core-firewall` | `suptr, supply` |  |
| `fw-corp` | `core-firewall` | `corptr, corp` |  |

## Service Connectivity & Multi-Hop Firewall Traversal (16 Links)

| Source (Zone) | Target (Zone) | Link Type | Ports | Firewall Hops |
|---|---|---|---|---|
| `edge` (`dmz`) | `apppx` (`app`) | `edge-proxy` | `tcp/80` | `fw-edge -> fw-core` |
| `apppx` (`app`) | `portal` (`life`) | `portal-upstream` | `tcp/80` | `fw-core` |
| `apppx` (`app`) | `yht` (`supply`) | `supply-upstream` | `tcp/8080` | `fw-core -> fw-supply` |
| `apppx` (`app`) | `boss` (`corp`) | `boss-upstream` | `tcp/8081` | `fw-core -> fw-corp` |
| `portal` (`life`) | `idhub` (`life`) | `idhub-auth` | `tcp/8101,tcp/3306` | `same-zone` |
| `yht` (`supply`) | `fty` (`supply`) | `mes-sync` | `tcp/8112` | `same-zone` |
| `boss` (`corp`) | `oa` (`corp`) | `oa-approval` | `tcp/8120,tcp/5432` | `same-zone` |
| `oa` (`corp`) | `boss` (`corp`) | `session-cache` | `tcp/6379` | `same-zone` |
| `boss` (`corp`) | `obs` (`obs`) | `observability` | `tcp/3000,tcp/3001,tcp/3100` | `fw-corp -> fw-core` |
| `oa` (`corp`) | `obs` (`obs`) | `audit-log` | `tcp/3001,tcp/3100` | `fw-corp -> fw-core` |
| `edge` (`dmz`) | `dns` (`obs`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-edge -> fw-core` |
| `apppx` (`app`) | `dns` (`obs`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `portal` (`life`) | `dns` (`obs`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `yht` (`supply`) | `dns` (`obs`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-supply -> fw-core` |
| `boss` (`corp`) | `dns` (`obs`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-corp -> fw-core` |
| `oa` (`corp`) | `dns` (`obs`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-corp -> fw-core` |
