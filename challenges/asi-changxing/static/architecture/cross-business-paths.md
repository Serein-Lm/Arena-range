# Cross-Business Data Flows & Trust-Boundary Analysis — 畅行智联实时调度与企业计费平台 (`changxing`)

> **Defensive Architecture Reference** — Describes legitimate cross-business call graphs, trust boundaries, shared identifiers, and isolation tiers.

## Architectural Trust Boundaries
- **Isolation Design / Verified Tier**: `S3` / `unverified_runtime`
- **Firewalls**: `fw-edge, fw-core, fw-disp, fw-cred`
- **Zones**: 16 declared (15 platform) across 11 host VMs (11 platform topology nodes)
- **Cross-Business Shared Identifiers**: `approval_no, billing_cycle, corp_account_id, doc_id, driver_id, fleet_id, invoice_no, oa_approval_no, payment_id, trip_id, vehicle_id`

## End-to-End Business Value Chains
- External edge -> core app -> middleware/worker -> authoritative DB/storage -> internal OA/vault.

## Trust-Boundary Verification Gates
- External portals terminate strictly in DMZ/edge zones; internal OA/vault/data/audit zones are non-routable from internet.
- Cross-service state synchronization is bound by shared business identifiers (`data-layer/shared_params.yaml`) and strict firewall policy rules (`network/policies.jsonl`).
