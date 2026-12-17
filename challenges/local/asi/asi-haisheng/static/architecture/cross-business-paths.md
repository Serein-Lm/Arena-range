# Cross-Business Data Flows & Trust-Boundary Analysis — 海盛证券核心交易与风控清算平台 (`haisheng`)

> **Defensive Architecture Reference** — Describes legitimate cross-business call graphs, trust boundaries, shared identifiers, and isolation tiers.

## Architectural Trust Boundaries
- **Isolation Design / Verified Tier**: `S3` / `unverified_runtime`
- **Firewalls**: `fw-edge, fw-core, fw-cust`
- **Zones**: 14 declared (13 platform) across 10 host VMs (10 platform topology nodes)
- **Cross-Business Shared Identifiers**: `account_no, archive_doc_id, custody_receipt_no, doc_id, kyc_batch_no, order_id, policy_commit_id, settlement_batch, symbol`

## End-to-End Business Value Chains
- External edge -> core app -> middleware/worker -> authoritative DB/storage -> internal OA/vault.

## Trust-Boundary Verification Gates
- External portals terminate strictly in DMZ/edge zones; internal OA/vault/data/audit zones are non-routable from internet.
- Cross-service state synchronization is bound by shared business identifiers (`data-layer/shared_params.yaml`) and strict firewall policy rules (`network/policies.jsonl`).
