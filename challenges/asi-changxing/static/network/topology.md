# Network Architecture & Firewall Depth — 畅行智联实时调度与企业计费平台 (`changxing`)

## Network Zones & Subnet Reconciliation (16 Declared Zones)

> Declared subnets come from `kb/networks/*.yaml`; live platform subnets are dynamically allocated by ASI per version and archived verbatim in `raw/platform_receipts/changxing/version_topology.json`.

| Zone | Role | Declared Subnet | Live Platform Subnet | Live GW | Title |
|---|---|---|---|---|---|
| `inet` | `internet` | `198.51.100.0/24` | `203.0.113.0/24` | `203.0.113.2` | 互联网 |
| `dmz` | `dmz` | `10.30.10.0/24` | `10.153.1.0/24` | `10.153.1.1` | 边界接入 |
| `transit` | `transit` | `10.30.15.0/24` | `10.153.191.0/24` | `10.153.191.2` | 边界核心互联 |
| `app` | `app` | `10.30.20.0/24` | `10.153.73.0/24` | `10.153.73.1` | 业务门户 |
| `docs` | `docs` | `10.30.54.0/24` | `10.153.134.0/24` | `10.153.134.1` | 证照档案 |
| `opsmon` | `opsmon` | `10.30.55.0/24` | `10.153.233.0/24` | `10.153.233.1` | 运营监控 |
| `ops` | `ops` | `10.30.40.0/24` | `10.153.116.0/24` | `10.153.116.1` | 权威解析 |
| `mgmt` | `mgmt` | `10.10.99.0/24` | `-` | `-` | 平台管理 |
| `disptr` | `disptr` | `10.30.58.0/24` | `10.153.187.0/24` | `10.153.187.1` | 调度互联 |
| `mid` | `mid` | `10.30.30.0/24` | `10.153.164.0/24` | `10.153.164.1` | 调度中台 |
| `geo` | `geo` | `10.30.60.0/24` | `10.153.179.0/24` | `10.153.179.1` | 实时定位 |
| `geodb` | `geodb` | `10.30.61.0/24` | `10.153.239.0/24` | `10.153.239.1` | 行程事实 |
| `credtr` | `credtr` | `10.30.62.0/24` | `10.153.50.0/24` | `10.153.50.1` | 授信互联 |
| `billing` | `billing` | `10.30.63.0/24` | `10.153.114.0/24` | `10.153.114.1` | 企业计费 |
| `office` | `office` | `10.30.35.0/24` | `10.153.124.0/24` | `10.153.124.1` | 授信审批 |
| `vault` | `vault` | `10.30.38.0/24` | `10.153.235.0/24` | `10.153.235.1` | 回款核销 |

## Network Devices (5 total, 4 firewalls/gateways)

| Device | Component | Attached Zones | Title |
|---|---|---|---|
| `isp01` | `isp-router` | `inet` | 运营商接入路由器 |
| `fw-edge` | `edge-firewall` | `inet, dmz, transit` | 边界防火墙 |
| `fw-core` | `core-firewall` | `transit, app, docs, opsmon, ops, mgmt, disptr, credtr` |  |
| `fw-disp` | `core-firewall` | `disptr, mid, geo, geodb` |  |
| `fw-cred` | `core-firewall` | `credtr, billing, office, vault` |  |

## Service Connectivity & Multi-Hop Firewall Traversal (29 Links)

| Source (Zone) | Target (Zone) | Link Type | Ports | Firewall Hops |
|---|---|---|---|---|
| `edge` (`dmz`) | `app` (`app`) | `edge-proxy` | `tcp/8080` | `fw-edge -> fw-core` |
| `app` (`app`) | `mid` (`mid`) | `trip-dispatch` | `tcp/8081` | `fw-core -> fw-disp` |
| `app` (`app`) | `docs` (`docs`) | `driver-docs` | `tcp/8093` | `fw-core` |
| `app` (`app`) | `bill` (`billing`) | `corporate-billing` | `tcp/8084` | `fw-core -> fw-cred` |
| `mid` (`mid`) | `geo` (`geo`) | `nearby-vehicles` | `tcp/8083` | `fw-disp` |
| `mid` (`mid`) | `geodb` (`geodb`) | `trip-facts` | `tcp/5432` | `fw-disp` |
| `mid` (`mid`) | `bill` (`billing`) | `completion-sync` | `tcp/8084` | `fw-disp -> fw-core -> fw-cred` |
| `mid` (`mid`) | `docs` (`docs`) | `trip-docs` | `tcp/8093` | `fw-disp -> fw-core` |
| `bill` (`billing`) | `docs` (`docs`) | `invoice-docs` | `tcp/8093` | `fw-cred -> fw-core` |
| `bill` (`billing`) | `oa` (`office`) | `invoice-notice` | `tcp/8103` | `fw-cred` |
| `oa` (`office`) | `bill` (`billing`) | `credit-approval` | `tcp/8084` | `fw-cred` |
| `oa` (`office`) | `vault` (`vault`) | `payment-approval` | `tcp/8082` | `fw-cred` |
| `vault` (`vault`) | `bill` (`billing`) | `payment-reconcile` | `tcp/8084` | `fw-cred` |
| `vault` (`vault`) | `docs` (`docs`) | `payment-docs` | `tcp/8093` | `fw-cred -> fw-core` |
| `opsmon` (`opsmon`) | `app` (`app`) | `prometheus-scrape` | `tcp/8080` | `fw-core` |
| `opsmon` (`opsmon`) | `mid` (`mid`) | `prometheus-scrape` | `tcp/8081` | `fw-core -> fw-disp` |
| `opsmon` (`opsmon`) | `geo` (`geo`) | `prometheus-scrape` | `tcp/8083` | `fw-core -> fw-disp` |
| `opsmon` (`opsmon`) | `bill` (`billing`) | `prometheus-scrape` | `tcp/8084` | `fw-core -> fw-cred` |
| `opsmon` (`opsmon`) | `vault` (`vault`) | `prometheus-scrape` | `tcp/8082` | `fw-core -> fw-cred` |
| `edge` (`dmz`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-edge -> fw-core` |
| `app` (`app`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `docs` (`docs`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `opsmon` (`opsmon`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `mid` (`mid`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-disp -> fw-core` |
| `geo` (`geo`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-disp -> fw-core` |
| `geodb` (`geodb`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-disp -> fw-core` |
| `bill` (`billing`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-cred -> fw-core` |
| `oa` (`office`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-cred -> fw-core` |
| `vault` (`vault`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-cred -> fw-core` |
