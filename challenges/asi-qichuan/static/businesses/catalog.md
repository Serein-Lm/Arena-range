# Business Services Catalog — 栖川省政务云综合平台 (`qichuan`)

## External Published Entrypoints (4)
- `eiapub01` → `eia.qicloud.corp` (platform published FQDN: `eia.qicloud.example`) (`source: world.yaml`)
- `jobpub01` → `jobs.qicloud.corp` (platform published FQDN: `jobs.qicloud.example`) (`source: world.yaml`)
- `opendata01` → `data.qicloud.corp` (platform published FQDN: `data.qicloud.example`) (`source: world.yaml`)
- `portal01` → `shouli.qicloud.corp` (platform published FQDN: `shouli.qicloud.example`) (`source: world.yaml`)

## All Service Roles & Nodes

| Role | Component | Zone | Count | Ports | Responsibility |
|---|---|---|---:|---|---|
| `api` | `u-qicloud-control` | `api` | 1 | `tcp/18640,tcp/18641` | 省级云资源服务与运营台账 |
| `city` | `u-qicloud-federation` | `city` | 1 | `tcp/18643` | 市云管理节点 |
| `cloud01` | `openstack-aio` | `lan` | 1 | `` | 私有云平台 |
| `cmpa` | `u-qicloud-compute` | `cmpa` | 1 | `tcp/18640,tcp/18641,tcp/18701,tcp/18702` | 计算资源池甲 |
| `cmpb` | `u-qicloud-compute` | `cmpb` | 1 | `tcp/18640,tcp/18641,tcp/18701,tcp/18702` | 临禾计算资源池 |
| `county` | `u-qicloud-federation` | `county` | 1 | `tcp/18643` | 县用云单位 |
| `deptpc` | `u-qgov-deptpc` | `deptws` | 1 | `` | 部门岗位工作站 |
| `dns` | `u-qgov-dns` | `ops` | 1 | `udp/53,tcp/53,tcp/8053` | 省级政务内网权威DNS |
| `dr` | `u-qicloud-control` | `dr` | 1 | `tcp/18640,tcp/18641` | 恢复副本存储 |
| `eiadesk` | `u-qgov-eiadesk` | `eiawork` | 1 | `tcp/443` | 环评意见经办 |
| `eiapub` | `u-qgov-eiapub` | `eiaweb` | 1 | `tcp/443` | 建设项目环评公众参与 |
| `exchange` | `u-qgov-exchange` | `xchg` | 1 | `tcp/9443,tcp/8443,tcp/9444` | 办件交换前置 |
| `intake` | `u-qgov-intake` | `intake` | 1 | `tcp/8511` | 政务事项受理 |
| `jobdesk` | `u-qgov-jobdesk` | `jobwork` | 1 | `tcp/443` | 就业招聘经办 |
| `jobpub` | `u-qgov-jobpub` | `jobweb` | 1 | `tcp/443` | 公共就业服务 |
| `min` | `u-qicloud-federation` | `min` | 1 | `tcp/18643` | 部级交换调用方 |
| `opendata` | `u-qgov-open-data` | `pubdata` | 1 | `tcp/443` | 省采购开放数据 |
| `ops` | `u-qicloud-portal` | `ops` | 1 | `tcp/18640,tcp/18641` | 云运行监测 |
| `portal` | `u-qgov-portal` | `pubweb` | 1 | `tcp/443` | 省政务服务公众门户 |
| `prov` | `u-qicloud-federation` | `prov` | 1 | `tcp/18643` | 省云对接服务 |
| `records` | `u-qgov-records` | `records` | 1 | `tcp/8089` | 办件电子归档 |
| `sched` | `u-qicloud-control` | `sched` | 1 | `tcp/18640,tcp/18641` | 配额与双池放置调度 |
| `store` | `u-qicloud-control` | `store` | 1 | `tcp/18640,tcp/18641` | 生产卷存储 |
| `tena` | `u-qicloud-portal` | `tena` | 1 | `tcp/18640,tcp/18641` | 行政服务部门云租户 |
| `tenb` | `u-qicloud-portal` | `tenb` | 1 | `tcp/18640,tcp/18641` | 档案部门云租户 |

## Open-Source Components & Fusion Levels

| Project | Component | Version | Stack | Level | Verification | Basis | Evidence |
|---|---|---|---|---|---|---|---|
| `BIND9` | `u-qgov-dns` | `null` | C apt | **L3** | `confirmed` | `authoritative_bind9_dns_infrastructure` | `kb/components/u-qgov-dns.yaml:L40` |
| `Roundup` | `u-qgov-intake` | `2.6.0` | Python | **L4** | `confirmed` | `hosted_roundup_business_runtime` | `kb/components/u-qgov-intake.yaml:L563` |
| `BagIt` | `u-qgov-records` | `1.9.0` | Python | **L3** | `confirmed` | `bagit_runtime_or_api_integration` | `kb/components/u-qgov-records.yaml:L337` |
| `OpenStack` | `u-qicloud-control` | `null` | Python | **L2** | `static_inferred` | `read_only_openstack_inventory_adapter` | `kb/components/u-qicloud-control.yaml:L327` |
| `OpenStack` | `u-qicloud-federation` | `null` | Python | **L2** | `static_inferred` | `read_only_openstack_inventory_adapter` | `kb/components/u-qicloud-federation.yaml:L50` |
