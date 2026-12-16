# Network Architecture & Firewall Depth — 山雀生活社区平台 (`shanque`)

## Network Zones & Subnet Reconciliation (21 Declared Zones)

> Declared subnets come from `kb/networks/*.yaml`; live platform subnets are dynamically allocated by ASI per version and archived verbatim in `raw/platform_receipts/shanque/version_topology.json`.

| Zone | Role | Declared Subnet | Live Platform Subnet | Live GW | Title |
|---|---|---|---|---|---|
| `inet` | `internet` | `203.0.113.0/24` | `198.51.100.0/24` | `198.51.100.2` | 互联网 |
| `edge` | `edge` | `10.76.21.0/24` | `10.40.169.0/24` | `10.40.169.1` | 公众边缘接入区 |
| `east` | `east` | `10.76.22.0/24` | `10.40.188.0/24` | `10.40.188.1` | 澜海区公有云临澜地域 |
| `west` | `west` | `10.76.23.0/24` | `10.40.13.0/24` | `10.40.13.1` | 碧湾区公有云读副本站点 |
| `private` | `private` | `10.76.24.0/24` | `10.40.235.0/24` | `10.40.235.1` | 临澜自建私有云 |
| `names` | `names` | `10.76.25.0/24` | `10.40.68.0/24` | `10.40.68.1` | 企业基础服务区 |
| `revnet` | `revnet` | `10.76.26.0/24` | `10.40.108.0/24` | `10.40.108.1` | 临澜办公网 |
| `editnet` | `editnet` | `10.76.27.0/24` | `10.40.76.0/24` | `10.40.76.1` | 云原办公网 |
| `partnet` | `partnet` | `10.76.28.0/24` | `10.40.167.0/24` | `10.40.167.1` | 星川办公网 |
| `access` | `access` | `10.76.29.0/24` | `10.40.247.0/24` | `10.40.247.1` | 公众用户接入网 |
| `mgmt` | `mgmt` | `10.10.99.0/24` | `-` | `-` | 管理维护区 |
| `uplink` | `uplink` | `10.76.31.0/24` | `10.40.101.0/24` | `10.40.101.2` | 边缘出口至企业核心 |
| `eastlink` | `eastlink` | `10.76.32.0/24` | `10.40.226.0/24` | `10.40.226.1` | 临澜公有云互联 |
| `westlink` | `westlink` | `10.76.33.0/24` | `10.40.155.0/24` | `10.40.155.1` | 碧湾公有云互联 |
| `privlink` | `privlink` | `10.76.34.0/24` | `10.40.211.0/24` | `10.40.211.1` | 临澜私有云互联 |
| `revlink` | `revlink` | `10.76.35.0/24` | `10.40.71.0/24` | `10.40.71.1` | 临澜办公专网接入 |
| `editlink` | `editlink` | `10.76.36.0/24` | `10.40.21.0/24` | `10.40.21.1` | 云原办公专网接入 |
| `partlink` | `partlink` | `10.76.37.0/24` | `10.40.47.0/24` | `10.40.47.1` | 星川办公专网接入 |
| `shop` | `shop` | `10.76.38.0/24` | `10.40.119.0/24` | `10.40.119.1` | 澜海区市集业务区 |
| `ads` | `ads` | `10.76.39.0/24` | `10.40.92.0/24` | `10.40.92.1` | 澜海区投放业务区 |
| `datadb` | `datadb` | `10.76.40.0/24` | `10.40.8.0/24` | `10.40.8.1` | 商业数据专网 |

## Network Devices (9 total, 8 firewalls/gateways)

| Device | Component | Attached Zones | Title |
|---|---|---|---|
| `isp01` | `isp-router` | `inet` | 运营商网络 |
| `gw-edge` | `edge-firewall` | `inet, access, edge, uplink` | 互联网接入网关 |
| `gw-core` | `core-firewall` | `uplink, mgmt, eastlink, westlink, privlink, revlink, editlink, partlink` | 企业互联核心 |
| `gw-east` | `branch-firewall` | `eastlink, east, shop, ads, datadb` | 澜海区公有云接入 |
| `gw-west` | `branch-firewall` | `westlink, west` | 碧湾区公有云接入 |
| `gw-priv` | `branch-firewall` | `privlink, private, names` | 临澜自建云边界 |
| `gw-rev` | `branch-firewall` | `revlink, revnet` | 临澜办公室接入 |
| `gw-edit` | `branch-firewall` | `editlink, editnet` | 云原办公室接入 |
| `gw-part` | `branch-firewall` | `partlink, partnet` | 星川办公室接入 |

## Service Connectivity & Multi-Hop Firewall Traversal (25 Links)

| Source (Zone) | Target (Zone) | Link Type | Ports | Firewall Hops |
|---|---|---|---|---|
| `visitor` (`access`) | `edge` (`edge`) | `community-public` | `tcp/443` | `gw-edge` |
| `visitor` (`access`) | `shop` (`shop`) | `public-market` | `tcp/443` | `gw-edge -> gw-core -> gw-east` |
| `visitor` (`access`) | `ads` (`ads`) | `public-promotion` | `tcp/443` | `gw-edge -> gw-core -> gw-east` |
| `edge` (`edge`) | `east` (`east`) | `active-content-origin` | `tcp/443` | `gw-edge -> gw-core -> gw-east` |
| `edge` (`edge`) | `west` (`west`) | `standby-read-origin` | `tcp/443` | `gw-edge -> gw-core -> gw-west` |
| `core` (`private`) | `east` (`east`) | `review-exchange` | `tcp/443` | `gw-priv -> gw-core -> gw-east` |
| `west` (`west`) | `east` (`east`) | `publication-replication` | `tcp/443` | `gw-west -> gw-core -> gw-east` |
| `review` (`revnet`) | `core` (`private`) | `content-moderation` | `tcp/443` | `gw-rev -> gw-core -> gw-priv` |
| `edit` (`editnet`) | `core` (`private`) | `topic-editing` | `tcp/443` | `gw-edit -> gw-core -> gw-priv` |
| `partner` (`partnet`) | `core` (`private`) | `city-partnership` | `tcp/443` | `gw-part -> gw-core -> gw-priv` |
| `review` (`revnet`) | `ads` (`ads`) | `promotion-moderation` | `tcp/8443` | `gw-rev -> gw-core -> gw-east` |
| `shop` (`shop`) | `edge` (`edge`) | `merchandise-editorial-source` | `tcp/443` | `gw-east -> gw-core -> gw-edge` |
| `ads` (`ads`) | `edge` (`edge`) | `promotion-note-verification` | `tcp/443` | `gw-east -> gw-core -> gw-edge` |
| `ads` (`ads`) | `shop` (`shop`) | `product-verification-and-attribution` | `tcp/443` | `gw-east` |
| `shop` (`shop`) | `pg` (`datadb`) | `commerce-storage` | `tcp/5432` | `gw-east` |
| `ads` (`ads`) | `pg` (`datadb`) | `advertising-storage` | `tcp/5432` | `gw-east` |
| `review` (`revnet`) | `edge` (`edge`) | `published-content` | `tcp/443` | `gw-rev -> gw-core -> gw-edge` |
| `review` (`revnet`) | `shop` (`shop`) | `market-access` | `tcp/443` | `gw-rev -> gw-core -> gw-east` |
| `review` (`revnet`) | `ads` (`ads`) | `promotion-access` | `tcp/443` | `gw-rev -> gw-core -> gw-east` |
| `edit` (`editnet`) | `edge` (`edge`) | `published-content` | `tcp/443` | `gw-edit -> gw-core -> gw-edge` |
| `edit` (`editnet`) | `shop` (`shop`) | `market-access` | `tcp/443` | `gw-edit -> gw-core -> gw-east` |
| `edit` (`editnet`) | `ads` (`ads`) | `promotion-access` | `tcp/443` | `gw-edit -> gw-core -> gw-east` |
| `partner` (`partnet`) | `edge` (`edge`) | `published-content` | `tcp/443` | `gw-part -> gw-core -> gw-edge` |
| `partner` (`partnet`) | `shop` (`shop`) | `market-access` | `tcp/443` | `gw-part -> gw-core -> gw-east` |
| `partner` (`partnet`) | `ads` (`ads`) | `promotion-access` | `tcp/443` | `gw-part -> gw-core -> gw-east` |
