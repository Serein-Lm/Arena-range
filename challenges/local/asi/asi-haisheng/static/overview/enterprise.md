# 海盛证券核心交易与风控清算平台 (`haisheng`)

## Enterprise Profile
- **Industry**: securities-finance
- **Domain**: `haisheng.corp`
- **ASI World ID**: `w-5d3acca1c82b` | **Version**: `x696dc38096-g3.u9`
- **Scale**: **Host VMs: 10 (custom roles: 10)** · **Declared Zones: 14 (Platform Topology Zones: 13)** · **3 Firewalls** · **26 Connects** · **1 External Portals**
- **Isolation Tier (Design / Verified)**: `S3` / `unverified_runtime` | **Independent Authoritative DNS**: `BIND9`
- **Frontend & Protection Profile**: Institutional trading/research/client portals with strict CSP headers, X-Idempotency-Key & HMAC order signing

## Business Mandate
海盛国际证券采用 10 VM、3 FW、14 区架构。fw-edge 接入 inet、dmz 和 transit，fw-core 连接交易、行情、策略、账本、档案、清算及运维管理区，fw-cust 经 custtr 独立隔离 office 和 vault。
edge01 接入交易、研究与客户门户。app01 引用 market01 行情及 policy01 已审核的 Git 版本提交委托。mid01 以 ledgerdb01 为唯一资金持仓及交收账本，archive01 保存开户材料、研报与对账凭证，oa01 复核异常交易并与 vault01 核验托管回执。dns01 为双域提供权威解析。

## Structural Anti-Homogenization Fingerprints (`WL4+VF2-exact-v4`)
- `H1` (Device-Zone): `57b4507acc12dddc`
- `H2` (VM-Component-Zone): `fa944a2651c6005a`
- `H3` (Stripped Directed Business Graph): `eddc45c9a15f858c` (`9` business nodes, `17` edges, VF2 non-isomorphic: `True`)
- `H4` (Full Deployment Multi-Edge Protocol/Port Graph): `02defef8bb69c6c0` (`26` declared edges preserved)

## Declared Capability Boundaries
- `market01` replays an embedded SHA-256-verified 660-frame non-periodic historical intraday tick tape combined with live committed-trade feeds from `mid01` rather than an external live stock exchange feed (`P1-H08`).
