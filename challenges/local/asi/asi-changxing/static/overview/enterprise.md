# 畅行智联实时调度与企业计费平台 (`changxing`)

## Enterprise Profile
- **Industry**: smart-mobility-fleet
- **Domain**: `changxing.corp`
- **ASI World ID**: `w-121aab817dcd` | **Version**: `x8078a3e94a-g2.u11`
- **Scale**: **Host VMs: 11 (custom roles: 11)** · **Declared Zones: 16 (Platform Topology Zones: 15)** · **4 Firewalls** · **29 Connects** · **1 External Portals**
- **Isolation Tier (Design / Verified)**: `S3` / `unverified_runtime` | **Independent Authoritative DNS**: `BIND9`
- **Frontend & Protection Profile**: 3 distinct compiled/obfuscated SPAs: passenger (Vue 3/Vite), driver (Preact 10/esbuild + live WebCrypto HMAC-SHA256), and corporate fleet (React 18/Vite + Homebox v0.10.3)

## Business Mandate
畅行智联出行科技有限公司采用 11 VM、4 台防火墙、16 区双分支架构。
fw-edge 经 transit 接入 fw-core。edge01 通过 Nginx 接入乘客、司机和企业门户，app01 处理预约与证照提交。
fw-disp 经 disptr 连接核心，mid01 查询 geo01 的 Redis GEO 运力，在 geodb01 的 PostgreSQL 16 写入行程和完单事件。
fw-cred 经 credtr 连接核心，bill01 在 MySQL 8 汇总计费、开票与对账，oa01 审批授信，vault01 核销回款。
docs01 通过 VersityGW 归档证照、合同和账单，opsmon01 集中采集五个业务服务指标，dns01 提供双域 BIND9 权威解析。

## Structural Anti-Homogenization Fingerprints (`WL4+VF2-exact-v4`)
- `H1` (Device-Zone): `02f06c46bb99e439`
- `H2` (VM-Component-Zone): `210b2673e9eda0bd`
- `H3` (Stripped Directed Business Graph): `098b9f1924ea1e3d` (`9` business nodes, `14` edges, VF2 non-isomorphic: `True`)
- `H4` (Full Deployment Multi-Edge Protocol/Port Graph): `bf4919c3661273bc` (`29` declared edges preserved)
