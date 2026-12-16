# Network Architecture & Firewall Depth — 星悦互动内容电商与创作者平台 (`xingyue`)

## Network Zones & Subnet Reconciliation (12 Declared Zones)

> Declared subnets come from `kb/networks/*.yaml`; live platform subnets are dynamically allocated by ASI per version and archived verbatim in `raw/platform_receipts/xingyue/version_topology.json`.

| Zone | Role | Declared Subnet | Live Platform Subnet | Live GW | Title |
|---|---|---|---|---|---|
| `inet` | `internet` | `198.51.100.0/24` | `203.0.113.0/24` | `203.0.113.2` | 外部互联网接入区 |
| `dmz` | `dmz` | `10.30.10.0/24` | `10.134.106.0/24` | `10.134.106.1` | 边界DMZ反代区 |
| `transit` | `transit` | `10.30.15.0/24` | `10.134.179.0/24` | `10.134.179.2` | 边界与核心防火墙互联段 |
| `app` | `app` | `10.30.20.0/24` | `10.134.94.0/24` | `10.134.94.1` | 外网社区与商城应用区 |
| `creator` | `creator` | `10.30.22.0/24` | `10.134.142.0/24` | `10.134.142.1` | 创作者工作室区 |
| `media` | `media` | `10.30.24.0/24` | `10.134.162.0/24` | `10.134.162.1` | 素材与目录检索区 |
| `mid` | `mid` | `10.30.30.0/24` | `10.134.192.0/24` | `10.134.192.1` | 中台订单与风控业务区 |
| `data` | `data` | `10.30.32.0/24` | `10.134.97.0/24` | `10.134.97.1` | 业务账本与会话区 |
| `office` | `office` | `10.30.35.0/24` | `10.134.196.0/24` | `10.134.196.1` | 内部运营与审批OA区 |
| `vault` | `vault` | `10.30.38.0/24` | `10.134.217.0/24` | `10.134.217.1` | 核心支付结算托管区 |
| `ops` | `ops` | `10.30.40.0/24` | `10.134.194.0/24` | `10.134.194.1` | 基础运维与DNS区 |
| `mgmt` | `mgmt` | `10.10.99.0/24` | `-` | `-` | 运维管理区 |

## Network Devices (3 total, 2 firewalls/gateways)

| Device | Component | Attached Zones | Title |
|---|---|---|---|
| `isp01` | `isp-router` | `inet` | 运营商接入路由器 |
| `fw-edge` | `edge-firewall` | `inet, dmz, transit` | 边界防火墙 |
| `fw-core` | `core-firewall` | `transit, app, creator, media, mid, data, office, vault, ops, mgmt` | 核心内网防火墙 |

## Service Connectivity & Multi-Hop Firewall Traversal (22 Links)

| Source (Zone) | Target (Zone) | Link Type | Ports | Firewall Hops |
|---|---|---|---|---|
| `edge` (`dmz`) | `app` (`app`) | `community-shop` | `tcp/8080` | `fw-edge -> fw-core` |
| `edge` (`dmz`) | `creator` (`creator`) | `creator-studio` | `tcp/3002` | `fw-edge -> fw-core` |
| `app` (`app`) | `media` (`media`) | `media-catalog` | `tcp/8090` | `fw-core` |
| `app` (`app`) | `db` (`data`) | `ledger-session` | `tcp/5432,tcp/6379` | `fw-core` |
| `creator` (`creator`) | `media` (`media`) | `media-catalog` | `tcp/8090` | `fw-core` |
| `creator` (`creator`) | `db` (`data`) | `ledger-session` | `tcp/5432,tcp/6379` | `fw-core` |
| `app` (`app`) | `mid` (`mid`) | `order-dispatch` | `tcp/7001` | `fw-core` |
| `mid` (`mid`) | `db` (`data`) | `ledger-access` | `tcp/5432` | `fw-core` |
| `oa` (`office`) | `db` (`data`) | `ledger-access` | `tcp/5432` | `fw-core` |
| `vault` (`vault`) | `db` (`data`) | `ledger-access` | `tcp/5432` | `fw-core` |
| `mid` (`mid`) | `oa` (`office`) | `commission-review` | `tcp/7003` | `fw-core` |
| `mid` (`mid`) | `vault` (`vault`) | `receipt-check` | `tcp/7004` | `fw-core` |
| `creator` (`creator`) | `oa` (`office`) | `payout-request` | `tcp/7003` | `fw-core` |
| `oa` (`office`) | `vault` (`vault`) | `payout-execute` | `tcp/7004` | `fw-core` |
| `edge` (`dmz`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-edge -> fw-core` |
| `app` (`app`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `creator` (`creator`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `media` (`media`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `mid` (`mid`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `db` (`data`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `oa` (`office`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `vault` (`vault`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
