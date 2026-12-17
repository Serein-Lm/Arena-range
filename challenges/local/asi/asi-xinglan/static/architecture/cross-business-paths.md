# Cross-Business Data Flows & Trust-Boundary Analysis — 星澜控股集团电商零售与物流云平台 (`xinglan`)

> **Defensive Architecture Reference** — Describes legitimate cross-business call graphs, trust boundaries, shared identifiers, and isolation tiers.

## Architectural Trust Boundaries
- **Isolation Design / Verified Tier**: `S3` / `unverified_runtime`
- **Firewalls**: `fw-edge, fw-core, fw-dc, fw-cloud, fw-dr, fw-ext, fw-wan, fw-rdc, fw-whse, fw-store`
- **Zones**: 31 declared (30 platform) across 26 host VMs (26 platform topology nodes)
- **Cross-Business Shared Identifiers**: `member_id, order_no, receipt_no, waybill_no`

## End-to-End Business Value Chains
- External edge -> core app -> middleware/worker -> authoritative DB/storage -> internal OA/vault.

## Trust-Boundary Verification Gates
- External portals terminate strictly in DMZ/edge zones; internal OA/vault/data/audit zones are non-routable from internet.
- Cross-service state synchronization is bound by shared business identifiers (`data-layer/shared_params.yaml`) and strict firewall policy rules (`network/policies.jsonl`).
