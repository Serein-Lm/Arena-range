# 澄衡统计协同监督平台 (`chengheng`)

## Enterprise Profile
- **Industry**: civic-ledger
- **Domain**: `chengheng.corp`
- **ASI World ID**: `w-e4f36b80c94f` | **Version**: `x3ad92dcd19-g1.u7`
- **Scale**: **Host VMs: 12 (custom roles: 12)** · **Declared Zones: 21 (Platform Topology Zones: 20)** · **8 Firewalls** · **27 Connects** · **1 External Portals**
- **Isolation Tier (Design / Verified)**: `S4` / `unverified_runtime` | **Independent Authoritative DNS**: `BIND9`
- **Frontend & Protection Profile**: Nginx TLS + Go 1.22 BFF + compiled/obfuscated Lit 3 Web-Components portal (`chengheng-portal.ee0ede01.js`, WebCrypto HMAC) + Vue 3 supervision console + Vikunja v2.8.0

## Business Mandate
澄衡公共服务部统筹清川、沅川两省市县公共服务受理窗口逐级报送月度服务台账，节点间启用 HMAC 身份签名校验与部级签名回执逐级返还，并依托内部权威域名解析、政务公开服务大厅、统计档案库与监督核查工作台实现跨级对账与异议整改闭环。

## Structural Anti-Homogenization Fingerprints (`WL4+VF2-exact-v4`)
- `H1` (Device-Zone): `28f0721d703a3a0f`
- `H2` (VM-Component-Zone): `99b1bdd04f3b1a94`
- `H3` (Stripped Directed Business Graph): `ba1c82fec5a10986` (`11` business nodes, `27` edges, VF2 non-isomorphic: `True`)
- `H4` (Full Deployment Multi-Edge Protocol/Port Graph): `587763a3bbe8ce85` (`27` declared edges preserved)
