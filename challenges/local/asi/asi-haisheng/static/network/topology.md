# Network Architecture & Firewall Depth — 海盛证券核心交易与风控清算平台 (`haisheng`)

## Network Zones & Subnet Reconciliation (14 Declared Zones)

> Declared subnets come from `kb/networks/*.yaml`; live platform subnets are dynamically allocated by ASI per version and archived verbatim in `raw/platform_receipts/haisheng/version_topology.json`.

| Zone | Role | Declared Subnet | Live Platform Subnet | Live GW | Title |
|---|---|---|---|---|---|
| `inet` | `internet` | `198.51.100.0/24` | `198.51.100.0/24` | `198.51.100.2` | 外部互联网接入区 |
| `dmz` | `dmz` | `10.20.10.0/24` | `10.145.224.0/24` | `10.145.224.1` | 边界DMZ反代区 |
| `transit` | `transit` | `10.20.15.0/24` | `10.145.114.0/24` | `10.145.114.2` | 边界与核心防火墙互联段 |
| `app` | `app` | `10.20.20.0/24` | `10.145.23.0/24` | `10.145.23.1` | 外网业务应用区 |
| `market` | `market` | `10.20.21.0/24` | `10.145.170.0/24` | `10.145.170.1` | 行情报价 |
| `mid` | `mid` | `10.20.30.0/24` | `10.145.141.0/24` | `10.145.141.1` | 中台业务区 |
| `ledger` | `ledger` | `10.20.31.0/24` | `10.145.21.0/24` | `10.145.21.1` | 权威总账 |
| `archive` | `archive` | `10.20.32.0/24` | `10.145.206.0/24` | `10.145.206.1` | 合规档案 |
| `policy` | `policy` | `10.20.33.0/24` | `10.145.240.0/24` | `10.145.240.1` | 策略发布 |
| `ops` | `ops` | `10.20.40.0/24` | `10.145.193.0/24` | `10.145.193.1` | 基础运维与DNS区 |
| `mgmt` | `mgmt` | `10.10.99.0/24` | `-` | `-` | 运维管理区 |
| `custtr` | `custtr` | `10.20.34.0/24` | `10.145.81.0/24` | `10.145.81.1` | 核心与托管互联段 |
| `office` | `office` | `10.20.35.0/24` | `10.145.106.0/24` | `10.145.106.1` | 内网办公合规区 |
| `vault` | `vault` | `10.20.38.0/24` | `10.145.145.0/24` | `10.145.145.1` | 核心清算托管区 |

## Network Devices (4 total, 3 firewalls/gateways)

| Device | Component | Attached Zones | Title |
|---|---|---|---|
| `isp01` | `isp-router` | `inet` | 运营商接入路由器 |
| `fw-edge` | `edge-firewall` | `inet, dmz, transit` | 边界防火墙 |
| `fw-core` | `core-firewall` | `transit, app, market, mid, ledger, archive, policy, ops, mgmt, custtr` | 核心内网防火墙 |
| `fw-cust` | `branch-firewall` | `custtr, office, vault` | 合规与资金托管防火墙 |

## Service Connectivity & Multi-Hop Firewall Traversal (26 Links)

| Source (Zone) | Target (Zone) | Link Type | Ports | Firewall Hops |
|---|---|---|---|---|
| `edge` (`dmz`) | `app` (`app`) | `edge-proxy` | `tcp/8080` | `fw-edge -> fw-core` |
| `app` (`app`) | `market` (`market`) | `market-quotes` | `tcp/8082` | `fw-core` |
| `app` (`app`) | `policy` (`policy`) | `risk-policy` | `tcp/8092` | `fw-core` |
| `app` (`app`) | `archive` (`archive`) | `document-storage` | `tcp/8091` | `fw-core` |
| `app` (`app`) | `ledgerdb` (`ledger`) | `ledger-sql` | `tcp/5432` | `fw-core` |
| `app` (`app`) | `mid` (`mid`) | `order-clearing` | `tcp/9001` | `fw-core` |
| `mid` (`mid`) | `market` (`market`) | `market-quotes` | `tcp/8082` | `fw-core` |
| `mid` (`mid`) | `policy` (`policy`) | `risk-policy` | `tcp/8092` | `fw-core` |
| `mid` (`mid`) | `ledgerdb` (`ledger`) | `ledger-sql` | `tcp/5432` | `fw-core` |
| `mid` (`mid`) | `archive` (`archive`) | `document-storage` | `tcp/8091` | `fw-core` |
| `mid` (`mid`) | `oa` (`office`) | `compliance-review` | `tcp/9003` | `fw-core -> fw-cust` |
| `oa` (`office`) | `vault` (`vault`) | `custody-receipt` | `tcp/9004` | `fw-cust` |
| `oa` (`office`) | `archive` (`archive`) | `document-storage` | `tcp/8091` | `fw-cust -> fw-core` |
| `oa` (`office`) | `ledgerdb` (`ledger`) | `ledger-sql` | `tcp/5432` | `fw-cust -> fw-core` |
| `vault` (`vault`) | `ledgerdb` (`ledger`) | `ledger-sql` | `tcp/5432` | `fw-cust -> fw-core` |
| `vault` (`vault`) | `archive` (`archive`) | `document-storage` | `tcp/8091` | `fw-cust -> fw-core` |
| `archive` (`archive`) | `ledgerdb` (`ledger`) | `ledger-sql` | `tcp/5432` | `fw-core` |
| `edge` (`dmz`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-edge -> fw-core` |
| `market` (`market`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `ledgerdb` (`ledger`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `archive` (`archive`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `policy` (`policy`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `app` (`app`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `mid` (`mid`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-core` |
| `oa` (`office`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-cust -> fw-core` |
| `vault` (`vault`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `fw-cust -> fw-core` |
