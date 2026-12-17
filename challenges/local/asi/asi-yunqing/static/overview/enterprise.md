# 云擎开源模型社区平台 (`yunqing`)

## Enterprise Profile
- **Industry**: ai-developer-saas
- **Domain**: `yunqing.internal`
- **ASI World ID**: `w-8b8e4d986fd8` | **Version**: `x2602cecf42-g1.u18`
- **Scale**: **Host VMs: 25 (custom roles: 25)** · **Declared Zones: 13 (Platform Topology Zones: 12)** · **3 Firewalls** · **127 Connects** · **21 External Portals**
- **Isolation Tier (Design / Verified)**: `S3` / `unverified_runtime` | **Independent Authoritative DNS**: `BIND9`
- **Frontend & Protection Profile**: OIDC + PKCE + SSO unified portal with 21 published developer web apps and internal OA/Wiki/Ops/DNS zone

## Business Mandate
云擎开源社区部署 25 台虚拟机，21 台通过 HTTP 对外发布，oa01、wiki01、ops01 和 ns01 仅在内网提供办公、知识库、运维和权威 DNS 服务。平台提供模型与数据集托管、应用运行、推理评测、社区协作与计费服务，支持 OIDC、PKCE 和单点登出。

## Structural Anti-Homogenization Fingerprints (`WL4+VF2-exact-v4`)
- `H1` (Device-Zone): `6f58ba1a74d63fca`
- `H2` (VM-Component-Zone): `b288366ed3e27e87`
- `H3` (Stripped Directed Business Graph): `d2826ceea068b8f7` (`23` business nodes, `93` edges, VF2 non-isomorphic: `True`)
- `H4` (Full Deployment Multi-Edge Protocol/Port Graph): `4dc05208f5d8d0ec` (`127` declared edges preserved)

## Declared Capability Boundaries
- `infer01` loads genuine Safetensors F32 weight tensors from `storage01` to compute real 64-dim L2-normalized embeddings (`/v1/embeddings`) and cosine-routed structured completions (`/v1/chat/completions`); due to the 1-vCPU / 1.5 GB RAM VM budget, `/v1/chat/completions` is a weight-backed semantic routing & structured response runtime rather than full 7B autoregressive neural text generation.
