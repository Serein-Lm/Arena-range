# Cross-Business Data Flows & Trust-Boundary Analysis — 星驰智能汽车企业平台 (`xingchi`)

> **Defensive Architecture Reference** — Describes legitimate cross-business call graphs, trust boundaries, shared identifiers, and isolation tiers.

## Architectural Trust Boundaries
- **Isolation Design / Verified Tier**: `S3` / `unverified_runtime`
- **Firewalls**: `fw-edge, fw-core, fw-supply, fw-corp`
- **Zones**: 11 declared (10 platform) across 10 host VMs (17 platform topology nodes)
- **Cross-Business Shared Identifiers**: `client_id, order_no, product_id, tenant_id`

## End-to-End Business Value Chains
- External edge -> core app -> middleware/worker -> authoritative DB/storage -> internal OA/vault.

## Trust-Boundary Verification Gates
- External portals terminate strictly in DMZ/edge zones; internal OA/vault/data/audit zones are non-routable from internet.
- Cross-service state synchronization is bound by shared business identifiers (`data-layer/shared_params.yaml`) and strict firewall policy rules (`network/policies.jsonl`).
