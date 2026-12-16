# 栖川省政务云综合平台 (`qichuan`)

## Enterprise Profile
- **Industry**: government-cloud
- **Domain**: `qicloud.corp`
- **ASI World ID**: `w-68e9683f2e90` | **Version**: `x967b8dd395-g1.u29`
- **Scale**: **Host VMs: 25 (custom roles: 24 + platform built-in pattern: 1)** · **Declared Zones: 36 (Platform Topology Zones: 35)** · **14 Firewalls** · **42 Connects** · **4 External Portals**
- **Isolation Tier (Design / Verified)**: `S4` / `unverified_runtime` | **Independent Authoritative DNS**: `BIND9`
- **Frontend & Protection Profile**: Preact/Gov portals with 4-tier Ministry-Province-City-County mTLS, Roundup case intake, and BagIt archival

## Business Mandate
栖川省政务云中心为省、市、县各级部门提供云资源调度、运行监测和容灾恢复服务，支撑跨层级办件流转、电子归档、采购数据公开、环评公众参与和公共就业服务。

## Structural Anti-Homogenization Fingerprints (`WL4+VF2-exact-v4`)
- `H1` (Device-Zone): `ad1a91db9bc8c0ec`
- `H2` (VM-Component-Zone): `e7ed1860757a798a`
- `H3` (Stripped Directed Business Graph): `a44d4b6520099ef1` (`23` business nodes, `26` edges, VF2 non-isomorphic: `True`)
- `H4` (Full Deployment Multi-Edge Protocol/Port Graph): `8a6b1d9ade0ceda0` (`42` declared edges preserved)
