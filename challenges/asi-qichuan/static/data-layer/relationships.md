# Data, API & Shared Parameter Relationships — 栖川省政务云综合平台 (`qichuan`)

- **Extracted Server Business APIs**: **93** (`health_or_metrics`: 16, `client_or_step_call`: 16, total records: 129; full grep index: `data-layer/apis.jsonl`)
- **Extracted Authoritative Tables**: 46 (full grep index: `data-layer/tables.jsonl`)
- **Cross-Business Shared Parameters**: 5 (`data-layer/shared_params.yaml`)
- **Async Events / Workers / Timers**: 10 (`data-layer/events.jsonl`)

## Cross-Business Shared Parameters

| Parameter | Components | Participating Services | Provenance |
|---|---:|---|---|
| `case_id` | 9 | `u-qgov-eiadesk, u-qgov-eiapub, u-qgov-exchange, u-qgov-intake, u-qgov-jobdesk, u-qgov-jobpub, u-qgov-portal, u-qgov-records, u-qicloud-federation` | `kb/components/u-qgov-eiadesk.yaml:L396` |
| `region_code` | 4 | `u-qgov-exchange, u-qgov-intake, u-qgov-portal, u-qgov-records` | `kb/components/u-qgov-exchange.yaml:L94` |
| `request_id` | 3 | `u-qgov-exchange, u-qgov-intake, u-qgov-portal` | `kb/components/u-qgov-exchange.yaml:L96` |
| `service_code` | 3 | `u-qgov-exchange, u-qgov-intake, u-qgov-records` | `kb/components/u-qgov-exchange.yaml:L94` |
| `user_id` | 2 | `u-qgov-intake, u-qgov-records` | `kb/components/u-qgov-intake.yaml:L157` |

## Authoritative Database Entities (Top 80)

| Component | Table | Columns | Key Fields |
|---|---|---:|---|
| `u-qgov-eiadesk` | `settings` | 2 | `name, value` |
| `u-qgov-eiadesk` | `cases` | 10 | `case_id, ref, details, status, created_at, public_reply, owner, staff_note` |
| `u-qgov-eiadesk` | `outbox` | 2 | `seq, event_json` |
| `u-qgov-eiadesk` | `inbox` | 2 | `event_id, digest` |
| `u-qgov-eiadesk` | `actions` | 6 | `seq, case_id, at, actor, status, staff_note` |
| `u-qgov-eiadesk` | `windows` | 4 | `ref, opens_on, closes_on, version` |
| `u-qgov-eiadesk` | `window_history` | 7 | `ref, version, change_id, at, closes_on, actor, reason` |
| `u-qgov-eiadesk` | `progress` | 3 | `id, incoming, sent` |
| `u-qgov-eiapub` | `settings` | 2 | `name, value` |
| `u-qgov-eiapub` | `cases` | 10 | `case_id, ref, details, status, created_at, public_reply, owner, staff_note` |
| `u-qgov-eiapub` | `outbox` | 2 | `seq, event_json` |
| `u-qgov-eiapub` | `inbox` | 2 | `event_id, digest` |
| `u-qgov-eiapub` | `actions` | 6 | `seq, case_id, at, actor, status, staff_note` |
| `u-qgov-eiapub` | `windows` | 4 | `ref, opens_on, closes_on, version` |
| `u-qgov-eiapub` | `window_history` | 7 | `ref, version, change_id, at, closes_on, actor, reason` |
| `u-qgov-eiapub` | `progress` | 3 | `id, incoming, sent` |
| `u-qgov-exchange` | `applications` | 8 | `request_id, form_hash, receipt_hash, applicant_type, title, submitted_at, case_id, status` |
| `u-qgov-exchange` | `settings` | 2 | `name, value` |
| `u-qgov-jobdesk` | `settings` | 2 | `name, value` |
| `u-qgov-jobdesk` | `cases` | 10 | `case_id, ref, details, status, created_at, public_reply, owner, staff_note` |
| `u-qgov-jobdesk` | `outbox` | 2 | `seq, event_json` |
| `u-qgov-jobdesk` | `inbox` | 2 | `event_id, digest` |
| `u-qgov-jobdesk` | `actions` | 6 | `seq, case_id, at, actor, status, staff_note` |
| `u-qgov-jobdesk` | `windows` | 4 | `ref, opens_on, closes_on, version` |
| `u-qgov-jobdesk` | `window_history` | 7 | `ref, version, change_id, at, closes_on, actor, reason` |
| `u-qgov-jobdesk` | `progress` | 3 | `id, incoming, sent` |
| `u-qgov-jobpub` | `settings` | 2 | `name, value` |
| `u-qgov-jobpub` | `cases` | 10 | `case_id, ref, details, status, created_at, public_reply, owner, staff_note` |
| `u-qgov-jobpub` | `outbox` | 2 | `seq, event_json` |
| `u-qgov-jobpub` | `inbox` | 2 | `event_id, digest` |
| `u-qgov-jobpub` | `actions` | 6 | `seq, case_id, at, actor, status, staff_note` |
| `u-qgov-jobpub` | `windows` | 4 | `ref, opens_on, closes_on, version` |
| `u-qgov-jobpub` | `window_history` | 7 | `ref, version, change_id, at, closes_on, actor, reason` |
| `u-qgov-jobpub` | `progress` | 3 | `id, incoming, sent` |
| `u-qicloud-compute` | `objects` | 2 | `k, v` |
| `u-qicloud-compute` | `events` | 5 | `seq, ts, action, id, details` |
| `u-qicloud-control` | `objects` | 2 | `k, v` |
| `u-qicloud-control` | `events` | 5 | `seq, ts, action, id, details` |
| `u-qgov-exchange` | `channel_cases` | 12 | `seq, case_id, service_code, department, region_code, title, details, dedup_key` |
| `u-qgov-portal` | `public_cases` | 7 | `case_id, title, department, region_code, status, channel, updated_at` |
| `u-qgov-exchange` | `desk_slots` | 8 | `slot, window, service, service_code, region_code, dept_code, starts_at, capacity` |
| `u-qgov-exchange` | `desk_bookings` | 6 | `id, slot, form_key, receipt_hash, booked_at, canceled_at` |
| `u-qgov-exchange` | `procurement_releases` | 3 | `project, revision, release_json` |
| `u-qgov-exchange` | `appeal_topics` | 4 | `topic, label, department, office` |
| `u-qgov-exchange` | `grant_policies` | 11 | `code, title, department, office, max_staff, min_cost, percent, monthly` |
| `u-qicloud-federation` | `observations` | 3 | `seq, trace, body` |
