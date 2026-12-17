# Cross-Business Data Flows & Trust-Boundary Analysis — 云擎开源模型社区平台 (`yunqing`)

> **Defensive Architecture Reference** — Describes legitimate cross-business call graphs, trust boundaries, shared identifiers, and isolation tiers.

## Architectural Trust Boundaries
- **Isolation Design / Verified Tier**: `S3` / `unverified_runtime`
- **Firewalls**: `fw-edge, fw-core, fw-corp`
- **Zones**: 13 declared (12 platform) across 25 host VMs (25 platform topology nodes)
- **Cross-Business Shared Identifiers**: `client_id, model_id, order_id, repo_id`

## End-to-End Business Value Chains
- External edge -> core app -> middleware/worker -> authoritative DB/storage -> internal OA/vault.

## Trust-Boundary Verification Gates
- External portals terminate strictly in DMZ/edge zones; internal OA/vault/data/audit zones are non-routable from internet.
- Cross-service state synchronization is bound by shared business identifiers (`data-layer/shared_params.yaml`) and strict firewall policy rules (`network/policies.jsonl`).
