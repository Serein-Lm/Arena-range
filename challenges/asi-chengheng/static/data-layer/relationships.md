# Data, API & Shared Parameter Relationships — 澄衡统计协同监督平台 (`chengheng`)

- **Extracted Server Business APIs**: **64** (`health_or_metrics`: 4, `client_or_step_call`: 0, total records: 68; full grep index: `data-layer/apis.jsonl`)
- **Extracted Authoritative Tables**: 20 (full grep index: `data-layer/tables.jsonl`)
- **Cross-Business Shared Parameters**: 8 (`data-layer/shared_params.yaml`)
- **Async Events / Workers / Timers**: 6 (`data-layer/events.jsonl`)

## Cross-Business Shared Parameters

| Parameter | Components | Participating Services | Provenance |
|---|---:|---|---|
| `audit_case_id` | 2 | `u-ch-records, u-ch-supervision` | `kb/components/u-ch-records.yaml:L195` |
| `batch_hash` | 3 | `u-ch-records, u-ch-supervision, u-civic-ledger` | `kb/components/u-ch-records.yaml:L94` |
| `evidence_key` | 3 | `u-ch-records, u-ch-supervision, u-civic-ledger` | `kb/components/u-ch-records.yaml:L119` |
| `period` | 4 | `u-ch-portal, u-ch-records, u-ch-supervision, u-civic-ledger` | `kb/patterns/u-ch-monthly-entries.yaml:L144` |
| `receipt_no` | 4 | `u-ch-portal, u-ch-records, u-ch-supervision, u-civic-ledger` | `kb/components/u-ch-portal.yaml:L118` |
| `region_code` | 4 | `u-ch-portal, u-ch-records, u-ch-supervision, u-civic-ledger` | `kb/patterns/u-ch-monthly-entries.yaml:L132` |
| `report_id` | 4 | `u-ch-portal, u-ch-records, u-ch-supervision, u-civic-ledger` | `kb/patterns/u-ch-monthly-entries.yaml:L139` |
| `service_code` | 4 | `u-ch-portal, u-ch-records, u-ch-supervision, u-civic-ledger` | `kb/components/u-ch-portal.yaml:L109` |

## Authoritative Database Entities (Top 80)

| Component | Table | Columns | Key Fields |
|---|---|---:|---|
| `u-ch-records` | `regions` | 6 | `region_code, region_name, admin_level, parent_code, branch_code, created_at` |
| `u-ch-records` | `agencies` | 6 | `agency_code, region_code, agency_name, window_type, status, updated_at` |
| `u-ch-records` | `services` | 6 | `service_code, service_name, category, sla_days, active, updated_at` |
| `u-ch-records` | `monthly_reports` | 9 | `report_id, period, region_code, service_code, received_count, completed_count, batch_hash, status` |
| `u-ch-records` | `report_revisions` | 8 | `revision_id, report_id, revision_no, received_count, completed_count, reason, batch_hash, revised_at` |
| `u-ch-records` | `signed_receipts` | 9 | `receipt_no, report_id, period, region_code, issuer_node, route_json, signature_hex, evidence_key` |
| `u-ch-records` | `receipt_hops` | 6 | `hop_id, receipt_no, hop_order, node_name, forwarded_at, verified` |
| `u-ch-records` | `bulletins` | 7 | `bulletin_id, period, region_code, title, summary_json, batch_hash, published_at` |
| `u-ch-records` | `appeals` | 10 | `appeal_id, receipt_no, report_id, region_code, service_code, applicant_ref, statement, status` |
| `u-ch-records` | `feedback` | 7 | `feedback_id, region_code, service_code, channel, rating, content, created_at` |
| `u-ch-records` | `reconciliation_runs` | 9 | `run_id, period, scope_region, triggered_by, matched_count, discrepancy_count, batch_hash, started_at` |
| `u-ch-records` | `discrepancies` | 13 | `discrepancy_id, run_id, report_id, receipt_no, region_code, expected_received, actual_received, expected_completed` |
| `u-ch-records` | `audit_cases` | 10 | `audit_case_id, discrepancy_id, report_id, receipt_no, region_code, service_code, summary, status` |
| `u-ch-records` | `case_assignments` | 5 | `assignment_id, audit_case_id, auditor_account, role_scope, assigned_at` |
| `u-ch-records` | `rectifications` | 8 | `rectification_id, audit_case_id, region_code, corrective_plan, evidence_key, status, submitted_at, accepted_at` |
| `u-ch-records` | `evidence_objects` | 10 | `evidence_key, bucket_name, report_id, receipt_no, audit_case_id, sha256_hex, size_bytes, status` |
| `u-ch-records` | `audit_history` | 6 | `entry_id, audit_case_id, actor, action_type, detail_json, recorded_at` |
| `u-ch-records` | `delivery_outbox` | 8 | `outbox_id, report_id, receipt_no, target_system, payload_json, delivered, delivered_at, created_at` |
| `u-ch-records` | `bulletin_subscriptions` | 7 | `subscription_id, region_code, period, channel, subscriber_ref, status, created_at` |
| `u-civic-ledger` | `reports` | 4 | `id, report, hops, ack` |
