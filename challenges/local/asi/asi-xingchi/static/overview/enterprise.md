# 星驰智能汽车企业平台 (`xingchi`)

## Enterprise Profile
- **Industry**: smart-automotive
- **Domain**: `xingchiauto.corp`
- **ASI World ID**: `w-aa1afd0edbd3` | **Version**: `x3651799df0-g1.u18`
- **Scale**: **Host VMs: 10 (custom roles: 10) · Container/Stack Env Nodes: 7 (Total Platform Topology Nodes: 17)** · **Declared Zones: 11 (Platform Topology Zones: 10)** · **4 Firewalls** · **16 Connects** · **1 External Portals**
- **Isolation Tier (Design / Verified)**: `S3` / `unverified_runtime` | **Independent Authoritative DNS**: `BIND9`
- **Frontend & Protection Profile**: Vue3/Vite + TypeScript SPA + WebCrypto BFF + enterprise SSO across 4 business domains

## Business Mandate
星驰智能汽车企业业务环境：采用多层分域隔离网络，涵盖公网边缘入口、应用区反向代理、车主统一身份与生态门户、供应链协同与多基地制造执行系统、运营管理后台、办公合规 OA 与可观测性平台。

## Structural Anti-Homogenization Fingerprints (`WL4+VF2-exact-v4`)
- `H1` (Device-Zone): `b594dcce36bb98aa`
- `H2` (VM-Component-Zone): `e4e076cf9fab5603`
- `H3` (Stripped Directed Business Graph): `da03759f36a1a6ba` (`16` business nodes, `10` edges, VF2 non-isomorphic: `True`)
- `H4` (Full Deployment Multi-Edge Protocol/Port Graph): `22b2592364bdd253` (`16` declared edges preserved)
