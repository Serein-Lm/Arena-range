# Network Architecture & Firewall Depth — 栖川省政务云综合平台 (`qichuan`)

## Network Zones & Subnet Reconciliation (36 Declared Zones)

> Declared subnets come from `kb/networks/*.yaml`; live platform subnets are dynamically allocated by ASI per version and archived verbatim in `raw/platform_receipts/qichuan/version_topology.json`.

| Zone | Role | Declared Subnet | Live Platform Subnet | Live GW | Title |
|---|---|---|---|---|---|
| `tena` | `tena` | `10.78.10.0/24` | `10.123.136.0/24` | `10.123.136.1` | 行政服务部门云租户 |
| `tenb` | `tenb` | `10.78.11.0/24` | `10.123.101.0/24` | `10.123.101.1` | 档案部门云租户 |
| `api` | `api` | `10.78.12.0/24` | `10.123.40.0/24` | `10.123.40.1` | 省级云资源服务与运营台账 |
| `sched` | `sched` | `10.78.13.0/24` | `10.123.110.0/24` | `10.123.110.1` | 配额与双池放置调度 |
| `cmpa` | `cmpa` | `10.78.14.0/24` | `10.123.255.0/24` | `10.123.255.1` | 计算资源池甲 |
| `cmpb` | `cmpb` | `10.78.15.0/24` | `10.123.164.0/24` | `10.123.164.1` | 临禾计算资源池 |
| `store` | `store` | `10.78.16.0/24` | `10.123.96.0/24` | `10.123.96.1` | 生产卷存储 |
| `dr` | `dr` | `10.78.17.0/24` | `10.123.57.0/24` | `10.123.57.1` | 恢复副本存储 |
| `ops` | `ops` | `10.78.18.0/24` | `10.123.34.0/24` | `10.123.34.1` | 云运行监测 |
| `lan` | `lan` | `10.78.19.0/24` | `10.123.201.0/24` | `10.123.201.1` | 原生 OpenStack 资源单元 |
| `coretr` | `coretr` | `10.78.20.0/24` | `10.123.170.0/24` | `10.123.170.4` | 分发出口至云核心 |
| `tenanttr` | `tenanttr` | `10.78.21.0/24` | `10.123.72.0/24` | `10.123.72.1` | 租户接入互联 |
| `ctltr` | `ctltr` | `10.78.22.0/24` | `10.123.51.0/24` | `10.123.51.1` | 云管互联 |
| `pooltr` | `pooltr` | `10.78.23.0/24` | `10.123.229.0/24` | `10.123.229.1` | 计算池互联 |
| `stortr` | `stortr` | `10.78.24.0/24` | `10.123.113.0/24` | `10.123.113.1` | 存储互联 |
| `opstr` | `opstr` | `10.78.25.0/24` | `10.123.109.0/24` | `10.123.109.1` | 监测互联 |
| `nattr` | `nattr` | `10.78.26.0/24` | `10.123.56.0/24` | `10.123.56.1` | 原生资源池互联 |
| `mgmt` | `mgmt` | `10.10.99.0/24` | `-` | `-` | 平台维护段 |
| `inet` | `internet` | `203.0.113.0/24` | `203.0.113.0/24` | `203.0.113.2` | 软件分发上联 |
| `min` | `min` | `10.79.10.0/24` | `10.10.121.0/24` | `10.10.121.1` | 部级交换调用方 |
| `prov` | `prov` | `10.79.11.0/24` | `10.10.171.0/24` | `10.10.171.1` | 省云对接服务 |
| `city` | `city` | `10.79.12.0/24` | `10.10.170.0/24` | `10.10.170.1` | 市云管理节点 |
| `county` | `county` | `10.79.13.0/24` | `10.10.137.0/24` | `10.10.137.1` | 县用云单位 |
| `wantr` | `wantr` | `10.79.14.0/24` | `10.10.128.0/24` | `10.10.128.1` | 省云外联互联 |
| `citytr` | `citytr` | `10.79.15.0/24` | `10.10.162.0/24` | `10.10.162.2` | 市级外网互联 |
| `intake` | `intake` | `10.80.10.0/24` | `10.177.131.0/24` | `10.177.131.1` | 政务服务受理区 |
| `records` | `records` | `10.80.11.0/24` | `10.177.77.0/24` | `10.177.77.1` | 部门电子档案区 |
| `pubweb` | `pubweb` | `10.80.12.0/24` | `10.177.214.0/24` | `10.177.214.1` | 公众门户区 |
| `xchg` | `xchg` | `10.80.13.0/24` | `10.177.94.0/24` | `10.177.94.1` | 办件交换前置区 |
| `xchgtr` | `xchgtr` | `10.80.14.0/24` | `10.177.130.0/24` | `10.177.130.1` | 交换接入互联 |
| `pubdata` | `pubdata` | `10.80.15.0/24` | `10.177.174.0/24` | `10.177.174.1` | 公共数据独立发布区 |
| `eiaweb` | `eiaweb` | `10.80.16.0/24` | `10.177.148.0/24` | `10.177.148.1` | 建设项目环评公众参与区 |
| `jobweb` | `jobweb` | `10.80.17.0/24` | `10.177.118.0/24` | `10.177.118.1` | 公共就业服务区 |
| `eiawork` | `eiawork` | `10.80.18.0/24` | `10.177.133.0/24` | `10.177.133.1` | 环评意见经办区 |
| `jobwork` | `jobwork` | `10.80.19.0/24` | `10.177.152.0/24` | `10.177.152.1` | 就业招聘经办区 |
| `deptws` | `deptws` | `10.80.20.0/24` | `10.177.40.0/24` | `10.177.40.1` | 部门岗位工作站区 |

## Network Devices (15 total, 14 firewalls/gateways)

| Device | Component | Attached Zones | Title |
|---|---|---|---|
| `isp01` | `isp-router` | `inet` | 分发上联网关 |
| `gw-egress` | `edge-firewall` | `inet, coretr, intake, pubweb` | 软件分发出口 |
| `gw-core` | `core-firewall` | `coretr, mgmt, tenanttr, ctltr, pooltr, stortr, opstr, nattr, xchgtr` | 省云核心 |
| `gw-tenant` | `branch-firewall` | `tenanttr, tena, tenb, wantr, records` | 部门租户接入 |
| `gw-ctl` | `dc-firewall` | `ctltr, api, sched` | 云管服务区网关 |
| `gw-fabric` | `dc-firewall` | `pooltr, cmpa, cmpb` | 计算资源池网关 |
| `gw-storage` | `dc-firewall` | `stortr, store, dr` | 卷与副本网关 |
| `gw-ops` | `dc-firewall` | `opstr, ops` | 云监测网关 |
| `gw-native` | `dc-firewall` | `nattr, lan` | 原生资源池网关 |
| `gw-wan` | `branch-firewall` | `wantr, min, prov, citytr` | 省云政务对接网关 |
| `gw-city` | `branch-firewall` | `citytr, city, county` | 市县政务接入 |
| `gw-xchg` | `branch-firewall` | `xchgtr, xchg` | 业务交换接入 |
| `gw-pubdata` | `branch-firewall` | `coretr, pubdata` | 公共数据分区接入 |
| `gw-dept-web` | `branch-firewall` | `coretr, eiaweb, jobweb` | 环评就业公众接入 |
| `gw-dept-office` | `branch-firewall` | `coretr, eiawork, jobwork, deptws` | 部门经办和职员访问 |

## Service Connectivity & Multi-Hop Firewall Traversal (42 Links)

| Source (Zone) | Target (Zone) | Link Type | Ports | Firewall Hops |
|---|---|---|---|---|
| `tena` (`tena`) | `api` (`api`) | `cloud-control-api` | `tcp/18640` | `gw-tenant -> gw-core -> gw-ctl` |
| `tenb` (`tenb`) | `api` (`api`) | `cloud-control-api` | `tcp/18640` | `gw-tenant -> gw-core -> gw-ctl` |
| `api` (`api`) | `sched` (`sched`) | `cloud-scheduler` | `tcp/18640` | `gw-ctl` |
| `api` (`api`) | `store` (`store`) | `cloud-storage-api` | `tcp/18640` | `gw-ctl -> gw-core -> gw-storage` |
| `sched` (`sched`) | `cmpa` (`cmpa`) | `compute-placement` | `tcp/18640` | `gw-ctl -> gw-core -> gw-fabric` |
| `sched` (`sched`) | `cmpb` (`cmpb`) | `compute-placement` | `tcp/18640` | `gw-ctl -> gw-core -> gw-fabric` |
| `cmpa` (`cmpa`) | `store` (`store`) | `volume-attach` | `tcp/18640` | `gw-fabric -> gw-core -> gw-storage` |
| `cmpb` (`cmpb`) | `store` (`store`) | `volume-attach` | `tcp/18640` | `gw-fabric -> gw-core -> gw-storage` |
| `store` (`store`) | `dr` (`dr`) | `dr-replication` | `tcp/18640` | `gw-storage` |
| `ops` (`ops`) | `tena` (`tena`) | `cloud-monitor` | `tcp/18641` | `gw-ops -> gw-core -> gw-tenant` |
| `ops` (`ops`) | `tenb` (`tenb`) | `cloud-monitor` | `tcp/18641` | `gw-ops -> gw-core -> gw-tenant` |
| `ops` (`ops`) | `api` (`api`) | `cloud-monitor` | `tcp/18641` | `gw-ops -> gw-core -> gw-ctl` |
| `ops` (`ops`) | `sched` (`sched`) | `cloud-monitor` | `tcp/18641` | `gw-ops -> gw-core -> gw-ctl` |
| `ops` (`ops`) | `cmpa` (`cmpa`) | `cloud-monitor` | `tcp/18641` | `gw-ops -> gw-core -> gw-fabric` |
| `ops` (`ops`) | `cmpb` (`cmpb`) | `cloud-monitor` | `tcp/18641` | `gw-ops -> gw-core -> gw-fabric` |
| `ops` (`ops`) | `store` (`store`) | `cloud-monitor` | `tcp/18641` | `gw-ops -> gw-core -> gw-storage` |
| `ops` (`ops`) | `dr` (`dr`) | `cloud-monitor` | `tcp/18641` | `gw-ops -> gw-core -> gw-storage` |
| `min` (`min`) | `prov` (`prov`) | `federation-sync` | `tcp/18643` | `gw-wan` |
| `county` (`county`) | `city` (`city`) | `federation-sync` | `tcp/18643` | `gw-city` |
| `city` (`city`) | `prov` (`prov`) | `federation-sync` | `tcp/18643` | `gw-city -> gw-wan` |
| `prov` (`prov`) | `api` (`api`) | `provincial-cloud-api` | `tcp/18640,tcp/18641` | `gw-wan -> gw-tenant -> gw-core -> gw-ctl` |
| `prov` (`prov`) | `ops` (`ops`) | `provincial-monitor` | `tcp/18641` | `gw-wan -> gw-tenant -> gw-core -> gw-ops` |
| `api` (`api`) | `intake` (`intake`) | `gov-intake-api` | `tcp/8511` | `gw-ctl -> gw-core -> gw-egress` |
| `intake` (`intake`) | `records` (`records`) | `gov-records-archive` | `tcp/8089` | `gw-egress -> gw-core -> gw-tenant` |
| `county` (`county`) | `portal` (`pubweb`) | `gov-portal-https` | `tcp/443` | `gw-city -> gw-wan -> gw-tenant -> gw-core -> gw-egress` |
| `city` (`city`) | `portal` (`pubweb`) | `gov-portal-https` | `tcp/443` | `gw-city -> gw-wan -> gw-tenant -> gw-core -> gw-egress` |
| `prov` (`prov`) | `portal` (`pubweb`) | `gov-portal-https` | `tcp/443` | `gw-wan -> gw-tenant -> gw-core -> gw-egress` |
| `portal` (`pubweb`) | `exchange` (`xchg`) | `portal-exchange` | `tcp/9443` | `gw-egress -> gw-core -> gw-xchg` |
| `intake` (`intake`) | `exchange` (`xchg`) | `intake-exchange` | `tcp/8443` | `gw-egress -> gw-core -> gw-xchg` |
| `prov` (`prov`) | `exchange` (`xchg`) | `prov-exchange` | `tcp/9444` | `gw-wan -> gw-tenant -> gw-core -> gw-xchg` |
| `county` (`county`) | `opendata` (`pubdata`) | `open-data-https` | `tcp/443` | `gw-city -> gw-wan -> gw-tenant -> gw-core -> gw-pubdata` |
| `county` (`county`) | `eiapub` (`eiaweb`) | `eia-public-https` | `tcp/443` | `gw-city -> gw-wan -> gw-tenant -> gw-core -> gw-dept-web` |
| `county` (`county`) | `jobpub` (`jobweb`) | `job-public-https` | `tcp/443` | `gw-city -> gw-wan -> gw-tenant -> gw-core -> gw-dept-web` |
| `deptpc` (`deptws`) | `eiadesk` (`eiawork`) | `eia-desk-https` | `tcp/443` | `gw-dept-office` |
| `deptpc` (`deptws`) | `jobdesk` (`jobwork`) | `job-desk-https` | `tcp/443` | `gw-dept-office` |
| `deptpc` (`deptws`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `gw-dept-office -> gw-core -> gw-ops` |
| `tena` (`tena`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `gw-tenant -> gw-core -> gw-ops` |
| `intake` (`intake`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `gw-egress -> gw-core -> gw-ops` |
| `records` (`records`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `gw-tenant -> gw-core -> gw-ops` |
| `portal` (`pubweb`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `gw-egress -> gw-core -> gw-ops` |
| `county` (`county`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `gw-city -> gw-wan -> gw-tenant -> gw-core -> gw-ops` |
| `api` (`api`) | `dns` (`ops`) | `internal-dns` | `udp/53,tcp/53,tcp/8053` | `gw-ctl -> gw-core -> gw-ops` |
