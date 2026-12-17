# Cross-Business Data Flows & Trust-Boundary Analysis — 山雀生活社区平台 (`shanque`)

> **Defensive Architecture Reference** — Describes legitimate cross-business call graphs, trust boundaries, shared identifiers, and isolation tiers.

## Architectural Trust Boundaries
- **Isolation Design / Verified Tier**: `S4` / `unverified_runtime`
- **Firewalls**: `gw-edge, gw-core, gw-east, gw-west, gw-priv, gw-rev, gw-edit, gw-part`
- **Zones**: 21 declared (20 platform) across 14 host VMs (14 platform topology nodes)
- **Cross-Business Shared Identifiers**: `creator_id, order_id, product_id`

## End-to-End Business Value Chains
- External edge -> core app -> middleware/worker -> authoritative DB/storage -> internal OA/vault.

## Trust-Boundary Verification Gates
- External portals terminate strictly in DMZ/edge zones; internal OA/vault/data/audit zones are non-routable from internet.
- Cross-service state synchronization is bound by shared business identifiers (`data-layer/shared_params.yaml`) and strict firewall policy rules (`network/policies.jsonl`).
