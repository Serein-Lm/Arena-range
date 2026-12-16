# Data, API & Shared Parameter Relationships — 畅行智联实时调度与企业计费平台 (`changxing`)

- **Extracted Server Business APIs**: **72** (`health_or_metrics`: 19, `client_or_step_call`: 0, total records: 91; full grep index: `data-layer/apis.jsonl`)
- **Extracted Authoritative Tables**: 39 (full grep index: `data-layer/tables.jsonl`)
- **Cross-Business Shared Parameters**: 11 (`data-layer/shared_params.yaml`)
- **Async Events / Workers / Timers**: 6 (`data-layer/events.jsonl`)

## Cross-Business Shared Parameters

| Parameter | Components | Participating Services | Provenance |
|---|---:|---|---|
| `approval_no` | 2 | `u-changxing-bill, u-changxing-oa` | `kb/components/u-changxing-bill.yaml:L75` |
| `billing_cycle` | 6 | `u-changxing-app, u-changxing-bill, u-changxing-geodb, u-changxing-mid, u-changxing-oa, u-changxing-vault` | `kb/components/u-changxing-app.yaml:L367` |
| `corp_account_id` | 6 | `u-changxing-app, u-changxing-bill, u-changxing-geodb, u-changxing-mid, u-changxing-oa, u-changxing-vault` | `kb/components/u-changxing-app.yaml:L69` |
| `doc_id` | 6 | `u-changxing-app, u-changxing-bill, u-changxing-docs, u-changxing-mid, u-changxing-oa, u-changxing-vault` | `kb/components/u-changxing-app.yaml:L415` |
| `driver_id` | 5 | `u-changxing-app, u-changxing-bill, u-changxing-geo, u-changxing-geodb, u-changxing-mid` | `kb/components/u-changxing-app.yaml:L1423` |
| `fleet_id` | 5 | `u-changxing-app, u-changxing-bill, u-changxing-geo, u-changxing-geodb, u-changxing-mid` | `kb/components/u-changxing-app.yaml:L1423` |
| `invoice_no` | 5 | `u-changxing-app, u-changxing-bill, u-changxing-mid, u-changxing-oa, u-changxing-vault` | `kb/components/u-changxing-app.yaml:L415` |
| `oa_approval_no` | 2 | `u-changxing-mid, u-changxing-vault` | `kb/components/u-changxing-mid.yaml:L336` |
| `payment_id` | 2 | `u-changxing-bill, u-changxing-vault` | `kb/components/u-changxing-bill.yaml:L85` |
| `trip_id` | 5 | `u-changxing-app, u-changxing-bill, u-changxing-geodb, u-changxing-mid, u-changxing-vault` | `kb/components/u-changxing-app.yaml:L1423` |
| `vehicle_id` | 5 | `u-changxing-app, u-changxing-bill, u-changxing-geo, u-changxing-geodb, u-changxing-mid` | `kb/components/u-changxing-app.yaml:L415` |

## Authoritative Database Entities (Top 80)

| Component | Table | Columns | Key Fields |
|---|---|---:|---|
| `u-changxing-app` | `corporate_accounts` | 12 | `corp_account_id, fleet_code, company_name, contact_name, contact_phone, tier, credit_limit_cny, monthly_spent_cny` |
| `u-changxing-app` | `ride_estimates` | 12 | `route_code, city, pickup_zone, dropoff_zone, vehicle_class, distance_km, duration_min, base_fare_cny` |
| `u-changxing-app` | `trips` | 21 | `trip_no, corp_account_id, fleet_code, passenger_name, pickup_addr, dropoff_addr, vehicle_class, driver_batch_no` |
| `u-changxing-app` | `trip_actions` | 3 | `trip_no, action, body` |
| `u-changxing-app` | `trip_links` | 4 | `trip_no, vehicle_id, invoice_no, doc_id` |
| `u-changxing-app` | `booking_intents` | 7 | `trip_no, corp_account_id, payload, state, mid_response, created_at, updated_at` |
| `u-changxing-app` | `corporate_invoices` | 8 | `invoice_no, corp_account_id, billing_cycle, amount_cny, trip_count, tax_id, status, issued_at` |
| `u-changxing-app` | `driver_applications` | 14 | `driver_batch_no, fleet_code, corp_account_id, driver_name, id_card_masked, plate_no, vehicle_class, permit_serial` |
| `u-changxing-app` | `partner_announcements` | 7 | `notice_id, title, category, fleet_code, summary, body, published_at` |
| `u-changxing-app` | `partner_fleets` | 9 | `fleet_code, fleet_name, city, active_vehicles, active_drivers, driver_onboarding_url, driver_batch_format, active_billing_cycle` |
| `u-changxing-app` | `partner_tariffs` | 8 | `tariff_id, city, vehicle_class, base_fare_cny, per_km_cny, per_min_cny, night_surcharge_pct, corp_discount_pct` |
| `u-changxing-app` | `partner_contracts` | 9 | `contract_no, partner_name, fleet_code, city, vehicle_quota, billing_cycle, settlement_term, status` |
| `u-changxing-app` | `sync_logs` | 5 | `id, worker_name, action, detail, created_at` |
| `u-changxing-bill` | `credit_accounts` | 4 | `corp_account_id, credit_cents, used_cents, approval_no` |
| `u-changxing-bill` | `credit_approvals` | 4 | `approval_no, corp_account_id, credit_cents, approved_at` |
| `u-changxing-bill` | `reconcile_batches` | 6 | `billing_cycle, corp_account_id, opening_count, opening_cents, total_count, total_cents` |
| `u-changxing-bill` | `trips_billing` | 8 | `trip_id, billing_cycle, corp_account_id, fare_cents, payload, receipt_id, synced_at, event_version` |
| `u-changxing-bill` | `invoices` | 6 | `invoice_no, trip_id, doc_id, status, notified, payment_id` |
| `u-changxing-bill` | `sync_conflicts` | 3 | `trip_id, fields_changed, recorded_at` |
| `u-changxing-geodb` | `drivers` | 2 | `driver_id, fleet_id` |
| `u-changxing-geodb` | `vehicles` | 4 | `vehicle_id, plate_no, fleet_id, vehicle_class` |
| `u-changxing-geodb` | `trips` | 9 | `trip_id, driver_id, vehicle_id, fleet_id, status, booking, completion, receipt` |
| `u-changxing-geodb` | `dispatch_events` | 6 | `trip_id, event_type, event_version, payload, occurred_at, delivered_at` |
| `u-changxing-geodb` | `trip_route_points` | 5 | `trip_id, point_type, lon, lat, recorded_at` |
| `u-changxing-mid` | `dispatch_managers` | 10 | `manager_id, username, full_name, department, role, salt, password_hash, email` |
| `u-changxing-mid` | `driver_archives` | 11 | `driver_batch_no, fleet_code, corp_account_id, driver_name, plate_no, vehicle_class, permit_serial, reviewer_id` |
| `u-changxing-mid` | `dispatch_trips` | 12 | `trip_no, corp_account_id, fleet_code, passenger_name, pickup_addr, dropoff_addr, vehicle_class, driver_batch_no` |
| `u-changxing-mid` | `billing_cycles` | 11 | `billing_cycle, fleet_code, city, corp_account_id, opening_trip_count, opening_amount_cny, total_trips, total_amount_cny` |
| `u-changxing-mid` | `billing_trips` | 12 | `trip_no, billing_cycle, fleet_code, corp_account_id, driver_batch_no, vehicle_class, distance_km, fare_cny` |
| `u-changxing-mid` | `billing_anomalies` | 8 | `anomaly_id, billing_cycle, corp_account_id, severity, category, summary, status, created_at` |
| `u-changxing-mid` | `dispatch_audit_logs` | 6 | `id, actor, action, target, detail, created_at` |
| `u-changxing-oa` | `invoice_inbox` | 3 | `invoice_no, doc_id, payload` |
| `u-changxing-oa` | `oa_notices` | 6 | `notice_id, title, category, author, body, published_at` |
| `u-changxing-oa` | `oa_approvals` | 10 | `approval_no, category, corp_account_id, billing_cycle, fleet_code, manager_id, status, credit_cents` |
| `u-changxing-oa` | `oa_directory` | 7 | `staff_id, full_name, username, department, title, email, ext_phone` |
| `u-changxing-vault` | `vault_custody_records` | 13 | `custody_record_id, corp_account_id, billing_cycle, fleet_code, driver_batch_no, required_manager_id, oa_approval_no, custody_key_id` |
| `u-changxing-vault` | `vault_audit_log` | 8 | `id, event_type, actor, corp_account_id, billing_cycle, result, detail, created_at` |
| `u-changxing-vault` | `payments` | 8 | `payment_id, invoice_no, trip_id, doc_id, amount_cny, corp_account_id, billing_cycle, settled_at` |
| `u-changxing-vault` | `settlement_tasks` | 8 | `payment_id, invoice_no, payload, state, bill_response, doc_id, last_error, updated_at` |
