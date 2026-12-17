# Cross-Business Data Flows & Trust-Boundary Analysis — 澄衡统计协同监督平台 (`chengheng`)

> **Defensive Architecture Reference** — Describes legitimate cross-business call graphs, trust boundaries, shared identifiers, and isolation tiers.

## Architectural Trust Boundaries
- **Isolation Design / Verified Tier**: `S4` / `unverified_runtime`
- **Firewalls**: `gw-edge, gw-core, gw-eprov, gw-ecity, gw-ecounty, gw-wprov, gw-wcity, gw-wcounty`
- **Zones**: 21 declared (20 platform) across 12 host VMs (12 platform topology nodes)
- **Cross-Business Shared Identifiers**: `audit_case_id, batch_hash, evidence_key, period, receipt_no, region_code, report_id, service_code`

## End-to-End Business Value Chains
- External edge -> core app -> middleware/worker -> authoritative DB/storage -> internal OA/vault.

## Trust-Boundary Verification Gates
- External portals terminate strictly in DMZ/edge zones; internal OA/vault/data/audit zones are non-routable from internet.
- Cross-service state synchronization is bound by shared business identifiers (`data-layer/shared_params.yaml`) and strict firewall policy rules (`network/policies.jsonl`).
