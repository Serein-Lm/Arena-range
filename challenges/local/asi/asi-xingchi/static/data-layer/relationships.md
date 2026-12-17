# Data, API & Shared Parameter Relationships — 星驰智能汽车企业平台 (`xingchi`)

- **Extracted Server Business APIs**: **205** (`health_or_metrics`: 6, `client_or_step_call`: 0, total records: 211; full grep index: `data-layer/apis.jsonl`)
- **Extracted Authoritative Tables**: 43 (full grep index: `data-layer/tables.jsonl`)
- **Cross-Business Shared Parameters**: 4 (`data-layer/shared_params.yaml`)
- **Async Events / Workers / Timers**: 2 (`data-layer/events.jsonl`)

## Cross-Business Shared Parameters

| Parameter | Components | Participating Services | Provenance |
|---|---:|---|---|
| `client_id` | 3 | `u-xcfty, u-xcidhub, u-xcobs` | `kb/components/u-xcfty.yaml:L1097` |
| `order_no` | 3 | `u-xcidhub, u-xcportal, u-xcyht` | `kb/components/u-xcidhub.yaml:L432` |
| `product_id` | 2 | `u-xcidhub, u-xcportal` | `kb/components/u-xcidhub.yaml:L422` |
| `tenant_id` | 2 | `u-xcfty, u-xcoa` | `kb/components/u-xcfty.yaml:L77` |

## Authoritative Database Entities (Top 80)

| Component | Table | Columns | Key Fields |
|---|---|---:|---|
| `u-xcfty` | `factory_plants` | 4 | `plant_code, plant_name, city, process_scope` |
| `u-xcfty` | `yht_tenants` | 15 | `tenant_id, tenant_name, tenant_code, mc_id, tenant_group_id, province, city, industry` |
| `u-xcfty` | `yht_tenant_users` | 10 | `id, tenant_id, user_id, user_code, user_name, user_email, user_password, user_mobile` |
| `u-xcfty` | `yht_passport_users` | 9 | `account_id, username, user_name, mobile, tenant_id, role_code, role, status` |
| `u-xcfty` | `suppliers` | 8 | `supplier_code, supplier_name, supplier_short_name, tenant_id, city, category, settle_status, created_at` |
| `u-xcfty` | `factory_services` | 7 | `service_id, system_code, service_name, frontend_host, backend_url, sso_enabled, status` |
| `u-xcfty` | `factory_scopes` | 5 | `id, service_id, scope_name, scope_desc, created_at` |
| `u-xcfty` | `materials` | 6 | `material_code, material_name, spec, unit, price, category` |
| `u-xcfty` | `purchase_orders` | 10 | `po_no, supplier_code, factory_code, material_code, qty, amount, status, tenant_id` |
| `u-xcfty` | `tms_waybills` | 10 | `waybill_no, po_no, supplier_code, origin_city, dest_city, vehicle_no, driver_name, driver_mobile` |
| `u-xcfty` | `wms_stocks` | 7 | `id, material_code, warehouse_code, plant_code, qty, locked_qty, updated_at` |
| `u-xcfty` | `plc_telemetry` | 8 | `id, line_code, station, device_tag, metric, val, unit, ts` |
| `u-xcidhub` | `accounts` | 19 | `account_id, username, nickname, mobile, email, password_hash, bcrypt_salt, login_type` |
| `u-xcidhub` | `service_centers` | 13 | `id, name, city, province, center_type, address, telephone, store_manager_name` |
| `u-xcidhub` | `car_models` | 9 | `car_type_code, car_type_name, inner_car_type_code, powertrain, base_price, cltc_range_km, seats, tagline` |
| `u-xcidhub` | `community_articles` | 11 | `article_id, product_id, channel_type, account_id, nickname, title, summary, content` |
| `u-xcidhub` | `community_attentions` | 4 | `id, account_id, target_account_id, created_at` |
| `u-xcidhub` | `ccp_leads` | 10 | `lead_id, customer_account_id, customer_name, mobile, city, car_type_code, store_id, channel` |
| `u-xcidhub` | `mall_orders` | 10 | `order_no, account_id, car_type_code, trim_name, color, delivery_store_id, amount, status` |
| `u-xcidhub` | `oauth_sessions` | 8 | `session_id, account_id, username, client_id, scope, status, created_at, expires_at` |
| `u-xcidhub` | `oauth_codes` | 7 | `code, account_id, client_id, redirect_uri, state, used, created_at` |
| `u-xcidhub` | `sms_codes` | 7 | `id, mobile, biz_type, code, source_ip, verified, created_at` |
| `u-xcidhub` | `short_urls` | 4 | `short_code, target_url, clicks, created_at` |
| `u-xcidhub` | `enterprise_tenants` | 5 | `domain, tenant_name, sso_enabled, idp_type, sso_url` |
| `u-xcoa` | `ehs_users` | 9 | `id, user_code, user_name, mobile, dept, login_type, password_sha256, status` |
| `u-xcoa` | `ehs_plans` | 13 | `id, plan_id, plan_code, title, supplier_code, supplier_name, course_type, paper_id` |
| `u-xcoa` | `ehs_signins` | 8 | `id, plan_id, record_id, user_name, mobile, id_card, sign_channel, signed_at` |
| `u-xcoa` | `ehs_exam_records` | 12 | `id, record_id, plan_id, paper_id, user_name, mobile, answers, score` |
| `u-xcoa` | `bpm_tenants` | 6 | `id, tenant_code, tenant_name, domain, sso_type, status` |
| `u-xcoa` | `bpm_external_tokens` | 7 | `id, s_token, external_user, company, mobile, status, created_at` |
| `u-xcoa` | `bpm_todos` | 13 | `id, todo_uid, title, biz_type, flow_node, applicant, dept, company` |
| `u-xcoa` | `contracts` | 13 | `id, contract_no, title, supplier_name, supplier_code, amount, currency, contract_type` |
| `u-xcoa` | `oa_notifications` | 7 | `id, title, category, level, publisher, publish_date, content` |
| `u-xcoa` | `ehs_course_progress` | 6 | `id, plan_id, user_name, chapter_id, progress_pct, updated_at` |
| `u-xcoa` | `bpm_user_preferences` | 5 | `id, user_key, pref_key, pref_value, updated_at` |
| `u-xcoa` | `mall_admin_leads` | 6 | `id, lead_id, customer_name, leads_sec_phone, channel_code, created_at` |
| `u-xcoa` | `starlink_op_logs` | 4 | `id, log_id, payload, created_at` |
| `u-xcoa` | `bos_objects` | 9 | `id, bucket, obj_key, content_type, content, acl, size, uploaded_by` |
| `u-xcoa` | `ois_files` | 10 | `id, identify, file_key, file_name, content_type, bucket, bos_key, size` |
| `u-xcoa` | `seb_accounts` | 6 | `id, account_name, org, currency, balance, updated_at` |
| `u-xcoa` | `seb_payments` | 9 | `id, trade_no, account_name, counterparty, channel, direction, amount, status` |
| `u-xcoa` | `bpm_persons` | 12 | `id, account_id, login_name, person_name, mobile, dept, store_code, position` |
| `u-xcyht` | `supply_orders` | 8 | `order_no, part_no, supplier, plant_site, qty, unit_price_cents, status, updated_at` |
