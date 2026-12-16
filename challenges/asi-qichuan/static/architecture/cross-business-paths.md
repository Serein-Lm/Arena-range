# Cross-Business Data Flows & Trust-Boundary Analysis — 栖川省政务云综合平台 (`qichuan`)

> **Defensive Architecture Reference** — Describes legitimate cross-business call graphs, trust boundaries, shared identifiers, and isolation tiers.

## Architectural Trust Boundaries
- **Isolation Design / Verified Tier**: `S4` / `unverified_runtime`
- **Firewalls**: `gw-egress, gw-core, gw-tenant, gw-ctl, gw-fabric, gw-storage, gw-ops, gw-native, gw-wan, gw-city, gw-xchg, gw-pubdata, gw-dept-web, gw-dept-office`
- **Zones**: 36 declared (35 platform) across 25 host VMs (25 platform topology nodes)
- **Cross-Business Shared Identifiers**: `case_id, region_code, request_id, service_code, user_id`

## End-to-End Business Value Chains
- External edge -> core app -> middleware/worker -> authoritative DB/storage -> internal OA/vault.

## Trust-Boundary Verification Gates
- External portals terminate strictly in DMZ/edge zones; internal OA/vault/data/audit zones are non-routable from internet.
- Cross-service state synchronization is bound by shared business identifiers (`data-layer/shared_params.yaml`) and strict firewall policy rules (`network/policies.jsonl`).
