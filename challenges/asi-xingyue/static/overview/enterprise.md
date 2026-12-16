# 星悦互动内容电商与创作者平台 (`xingyue`)

## Enterprise Profile
- **Industry**: social-creator-commerce
- **Domain**: `xingyue.corp`
- **ASI World ID**: `w-78960a9c2c00` | **Version**: `x9bca724cf5-g1.u8`
- **Scale**: **Host VMs: 9 (custom roles: 9)** · **Declared Zones: 12 (Platform Topology Zones: 11)** · **2 Firewalls** · **22 Connects** · **1 External Portals**
- **Isolation Tier (Design / Verified)**: `S3` / `unverified_runtime` | **Independent Authoritative DNS**: `BIND9`
- **Frontend & Protection Profile**: 3 compiled/obfuscated enterprise SPAs across social (Svelte 5), shop (Vue 3), and creator (SolidJS 1.9) via Vite 6 + Terser + javascript-obfuscator with live WebCrypto HMAC-SHA256 signing + Remark42 v1.19.0

## Business Mandate
星悦互动以 9 台 VM、2 台防火墙划分 12 区。fw-edge 连接 inet、dmz、transit，fw-core 经 transit 接入 app、creator、media、mid、data、office、vault、ops、mgmt。
edge01 分流社区、商城与工作室。app01 与 creator01 共用 media01 的对象存储和目录检索，db01 承载 PostgreSQL 业务账本与 Redis 会话。
mid01 负责履约分佣，oa01 核验提现，vault01 清算并签发回执，dns01 提供双域权威解析。

## Structural Anti-Homogenization Fingerprints (`WL4+VF2-exact-v4`)
- `H1` (Device-Zone): `b1cf9275e90f726a`
- `H2` (VM-Component-Zone): `794d04a987ce6b98`
- `H3` (Stripped Directed Business Graph): `ee97a7d0769e4488` (`8` business nodes, `14` edges, VF2 non-isomorphic: `True`)
- `H4` (Full Deployment Multi-Edge Protocol/Port Graph): `62dad4324dcae84a` (`22` declared edges preserved)
