# Network Architecture & Firewall Depth — 澄衡统计协同监督平台 (`chengheng`)

## Network Zones & Subnet Reconciliation (21 Declared Zones)

> Declared subnets come from `kb/networks/*.yaml`; live platform subnets are dynamically allocated by ASI per version and archived verbatim in `raw/platform_receipts/chengheng/version_topology.json`.

| Zone | Role | Declared Subnet | Live Platform Subnet | Live GW | Title |
|---|---|---|---|---|---|
| `min` | `min` | `10.73.10.0/24` | `10.135.171.0/24` | `10.135.171.1` | 澄衡公共服务部业务统计司 |
| `hub` | `hub` | `10.73.11.0/24` | `10.135.90.0/24` | `10.135.90.1` | 公共服务数据交换枢纽 |
| `eprov` | `eprov` | `10.73.12.0/24` | `10.135.62.0/24` | `10.135.62.1` | 清川省数据协同处 |
| `ecity` | `ecity` | `10.73.13.0/24` | `10.135.57.0/24` | `10.135.57.1` | 临溪市业务汇总中心 |
| `ecounty` | `ecounty` | `10.73.14.0/24` | `10.135.180.0/24` | `10.135.180.1` | 松陵县综合受理窗口 |
| `wprov` | `wprov` | `10.73.15.0/24` | `10.135.201.0/24` | `10.135.201.1` | 沅川省数据协同处 |
| `wcity` | `wcity` | `10.73.16.0/24` | `10.135.79.0/24` | `10.135.79.1` | 宁沣市业务汇总中心 |
| `wcounty` | `wcounty` | `10.73.17.0/24` | `10.135.78.0/24` | `10.135.78.1` | 岚溪县综合受理窗口 |
| `mgmt` | `mgmt` | `10.10.99.0/24` | `-` | `-` | 运行维护 |
| `eback` | `eback` | `10.73.19.0/24` | `10.135.18.0/24` | `10.135.18.1` | 清川骨干至省互联 |
| `emetro` | `emetro` | `10.73.20.0/24` | `10.135.153.0/24` | `10.135.153.2` | 清川省至市互联 |
| `eaccess` | `eaccess` | `10.73.21.0/24` | `10.135.88.0/24` | `10.135.88.1` | 清川市至县互联 |
| `wback` | `wback` | `10.73.22.0/24` | `10.135.169.0/24` | `10.135.169.1` | 沅川骨干至省互联 |
| `wmetro` | `wmetro` | `10.73.23.0/24` | `10.135.173.0/24` | `10.135.173.2` | 沅川省至市互联 |
| `waccess` | `waccess` | `10.73.24.0/24` | `10.135.242.0/24` | `10.135.242.1` | 沅川市至县互联 |
| `inet` | `internet` | `203.0.113.0/24` | `192.0.2.0/24` | `192.0.2.2` | 公众访问与软件分发上联网段 |
| `coretr` | `coretr` | `10.73.26.0/24` | `10.135.181.0/24` | `10.135.181.2` | 边界至业务核心互联 |
| `dns` | `dns` | `10.73.27.0/24` | `10.135.158.0/24` | `10.135.158.1` | 内部权威域名解析区 |
| `dmz` | `dmz` | `10.73.28.0/24` | `10.135.220.0/24` | `10.135.220.1` | 政务公开服务大厅外联区 |
| `data` | `data` | `10.73.29.0/24` | `10.135.241.0/24` | `10.135.241.1` | 统计档案与对象存储核心区 |
| `audit` | `audit` | `10.73.30.0/24` | `10.135.142.0/24` | `10.135.142.1` | 统计监督核查与指标区 |

## Network Devices (9 total, 8 firewalls/gateways)

| Device | Component | Attached Zones | Title |
|---|---|---|---|
| `isp01` | `isp-router` | `inet` | 公网接入与软件分发网关 |
| `gw-edge` | `edge-firewall` | `inet, dmz, coretr` | 外联边界与DMZ防火墙 |
| `gw-core` | `core-firewall` | `coretr, min, hub, mgmt, dns, data, audit, eback, wback` | 部级枢纽数据与监督核心防火墙 |
| `gw-eprov` | `branch-firewall` | `eback, eprov, emetro` | 清川省级接入防火墙 |
| `gw-ecity` | `branch-firewall` | `emetro, ecity, eaccess` | 清川市级汇聚防火墙 |
| `gw-ecounty` | `branch-firewall` | `eaccess, ecounty` | 清川县级接入防火墙 |
| `gw-wprov` | `branch-firewall` | `wback, wprov, wmetro` | 沅川省级接入防火墙 |
| `gw-wcity` | `branch-firewall` | `wmetro, wcity, waccess` | 沅川市级汇聚防火墙 |
| `gw-wcounty` | `branch-firewall` | `waccess, wcounty` | 沅川县级接入防火墙 |

## Service Connectivity & Multi-Hop Firewall Traversal (27 Links)

| Source (Zone) | Target (Zone) | Link Type | Ports | Firewall Hops |
|---|---|---|---|---|
| `ecounty` (`ecounty`) | `ecity` (`ecity`) | `civic-exchange` | `tcp/17840` | `gw-ecounty -> gw-ecity` |
| `ecity` (`ecity`) | `eprov` (`eprov`) | `civic-exchange` | `tcp/17840` | `gw-ecity -> gw-eprov` |
| `eprov` (`eprov`) | `hub` (`hub`) | `civic-exchange` | `tcp/17840` | `gw-eprov -> gw-core` |
| `wcounty` (`wcounty`) | `wcity` (`wcity`) | `civic-exchange` | `tcp/17840` | `gw-wcounty -> gw-wcity` |
| `wcity` (`wcity`) | `wprov` (`wprov`) | `civic-exchange` | `tcp/17840` | `gw-wcity -> gw-wprov` |
| `wprov` (`wprov`) | `hub` (`hub`) | `civic-exchange` | `tcp/17840` | `gw-wprov -> gw-core` |
| `hub` (`hub`) | `min` (`min`) | `civic-exchange` | `tcp/17840` | `gw-core` |
| `portal` (`dmz`) | `hub` (`hub`) | `portal-gateway` | `tcp/18443` | `gw-edge -> gw-core` |
| `min` (`min`) | `ledgerdb` (`data`) | `ledger-sync` | `tcp/5432,tcp/7070` | `gw-core` |
| `hub` (`hub`) | `ledgerdb` (`data`) | `ledger-sync` | `tcp/5432,tcp/6379` | `gw-core` |
| `eprov` (`eprov`) | `ledgerdb` (`data`) | `ledger-sync` | `tcp/5432` | `gw-eprov -> gw-core` |
| `ecity` (`ecity`) | `ledgerdb` (`data`) | `ledger-sync` | `tcp/5432` | `gw-ecity -> gw-eprov -> gw-core` |
| `ecounty` (`ecounty`) | `ledgerdb` (`data`) | `ledger-sync` | `tcp/5432` | `gw-ecounty -> gw-ecity -> gw-eprov -> gw-core` |
| `wprov` (`wprov`) | `ledgerdb` (`data`) | `ledger-sync` | `tcp/5432` | `gw-wprov -> gw-core` |
| `wcity` (`wcity`) | `ledgerdb` (`data`) | `ledger-sync` | `tcp/5432` | `gw-wcity -> gw-wprov -> gw-core` |
| `wcounty` (`wcounty`) | `ledgerdb` (`data`) | `ledger-sync` | `tcp/5432` | `gw-wcounty -> gw-wcity -> gw-wprov -> gw-core` |
| `audit` (`audit`) | `ledgerdb` (`data`) | `supervision-archive` | `tcp/5432,tcp/7070,tcp/9100` | `gw-core` |
| `audit` (`audit`) | `min` (`min`) | `metrics-scrape` | `tcp/9100` | `gw-core` |
| `audit` (`audit`) | `hub` (`hub`) | `metrics-scrape` | `tcp/9100` | `gw-core` |
| `audit` (`audit`) | `eprov` (`eprov`) | `metrics-scrape` | `tcp/9100` | `gw-core -> gw-eprov` |
| `audit` (`audit`) | `ecity` (`ecity`) | `metrics-scrape` | `tcp/9100` | `gw-core -> gw-eprov -> gw-ecity` |
| `audit` (`audit`) | `ecounty` (`ecounty`) | `metrics-scrape` | `tcp/9100` | `gw-core -> gw-eprov -> gw-ecity -> gw-ecounty` |
| `audit` (`audit`) | `wprov` (`wprov`) | `metrics-scrape` | `tcp/9100` | `gw-core -> gw-wprov` |
| `audit` (`audit`) | `wcity` (`wcity`) | `metrics-scrape` | `tcp/9100` | `gw-core -> gw-wprov -> gw-wcity` |
| `audit` (`audit`) | `wcounty` (`wcounty`) | `metrics-scrape` | `tcp/9100` | `gw-core -> gw-wprov -> gw-wcity -> gw-wcounty` |
| `audit` (`audit`) | `portal` (`dmz`) | `metrics-scrape` | `tcp/9100` | `gw-core -> gw-edge` |
| `min` (`min`) | `audit` (`audit`) | `supervision-portal` | `tcp/443` | `gw-core` |
