# Cross-Business Data Flows & Trust-Boundary Analysis — 星悦互动内容电商与创作者平台 (`xingyue`)

> **Defensive Architecture Reference** — Describes legitimate cross-business call graphs, trust boundaries, shared identifiers, and isolation tiers.

## Architectural Trust Boundaries
- **Isolation Design / Verified Tier**: `S3` / `unverified_runtime`
- **Firewalls**: `fw-edge, fw-core`
- **Zones**: 12 declared (11 platform) across 9 host VMs (9 platform topology nodes)
- **Cross-Business Shared Identifiers**: `commission_entry_id, contract_no, creator_id, media_key, oa_approval_no, payment_id, request_id, settlement_batch_id, settlement_receipt_no, shop_order_no, user_id, wallet_order_no, work_id`

## End-to-End Business Value Chains
- External edge -> core app -> middleware/worker -> authoritative DB/storage -> internal OA/vault.

## Trust-Boundary Verification Gates
- External portals terminate strictly in DMZ/edge zones; internal OA/vault/data/audit zones are non-routable from internet.
- Cross-service state synchronization is bound by shared business identifiers (`data-layer/shared_params.yaml`) and strict firewall policy rules (`network/policies.jsonl`).
