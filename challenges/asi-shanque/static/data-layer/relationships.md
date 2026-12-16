# Data, API & Shared Parameter Relationships — 山雀生活社区平台 (`shanque`)

- **Extracted Server Business APIs**: **34** (`health_or_metrics`: 8, `client_or_step_call`: 39, total records: 81; full grep index: `data-layer/apis.jsonl`)
- **Extracted Authoritative Tables**: 26 (full grep index: `data-layer/tables.jsonl`)
- **Cross-Business Shared Parameters**: 3 (`data-layer/shared_params.yaml`)
- **Async Events / Workers / Timers**: 2 (`data-layer/events.jsonl`)

## Cross-Business Shared Parameters

| Parameter | Components | Participating Services | Provenance |
|---|---:|---|---|
| `creator_id` | 7 | `u-shanque-core, u-shanque-east, u-shanque-edit, u-shanque-partner, u-shanque-review, u-shanque-visitor, u-shanque-west` | `kb/patterns/u-shanque-content-activation-01.yaml:L1791` |
| `order_id` | 2 | `u-shanque-ads, u-shanque-shop` | `kb/patterns/u-shanque-content-activation-03.yaml:L1525` |
| `product_id` | 6 | `u-shanque-ads, u-shanque-partner, u-shanque-pg, u-shanque-review, u-shanque-shop, u-shanque-visitor` | `kb/patterns/u-shanque-content-activation-03.yaml:L1519` |

## Authoritative Database Entities (Top 80)

| Component | Table | Columns | Key Fields |
|---|---|---:|---|
| `u-shanque-shop` | `shop_products` | 11 | `product_id, sku, title, description, price_cents, stock, note_id, note_title` |
| `u-shanque-shop` | `shop_orders` | 12 | `order_id, idempotency_hash, product_id, quantity, unit_price_cents, state, campaign_id, click_id` |
| `u-shanque-shop` | `shop_wallet_accounts` | 4 | `account_id, role, balance_cents, updated_at` |
| `u-shanque-shop` | `shop_wallet_entries` | 7 | `entry_id, order_id, debit_account, credit_account, amount_cents, kind, created_at` |
| `u-shanque-shop` | `shop_payments` | 5 | `payment_id, order_id, amount_cents, kind, paid_at` |
| `u-shanque-shop` | `shop_refunds` | 4 | `refund_id, payment_id, amount_cents, refunded_at` |
| `u-shanque-shop` | `shop_ledger` | 6 | `event_no, order_id, state, stock_delta, refunded_cents, at_time` |
| `u-shanque-shop` | `shop_attribution_outbox` | 8 | `event_id, order_id, state, campaign_id, click_id, product_id, total_cents, acknowledged_at` |
| `u-shanque-east` | `creators` | 3 | `id, name, digest` |
| `u-shanque-east` | `creator_requests` | 2 | `keyhash, creator` |
| `u-shanque-east` | `local_settings` | 2 | `name, value` |
| `u-shanque-east` | `media` | 4 | `id, owner, sha, bytes` |
| `u-shanque-east` | `drafts` | 5 | `id, owner, ref, fingerprint, doc` |
| `u-shanque-east` | `cases` | 2 | `id, doc` |
| `u-shanque-east` | `public_notes` | 3 | `id, media, doc` |
| `u-shanque-east` | `events` | 4 | `seq, topic, event_id, doc` |
| `u-shanque-east` | `cursors` | 2 | `name, seq` |
| `u-shanque-east` | `delivered` | 2 | `id, fingerprint` |
| `u-shanque-east` | `office_audit` | 4 | `seq, note, role, record` |
| `u-shanque-ads` | `advertisers` | 5 | `id, name, token_hash, signup_hash, created_at` |
| `u-shanque-ads` | `campaigns` | 15 | `id, owner, request_key, fingerprint, name, note_id, product_id, creative_title` |
| `u-shanque-ads` | `creative_reviews` | 4 | `campaign_id, decision, reason, decided_at` |
| `u-shanque-ads` | `impressions` | 4 | `id, campaign_id, click_hash, created_at` |
| `u-shanque-ads` | `charges` | 4 | `impression_id, campaign_id, amount_cents, charged_at` |
| `u-shanque-ads` | `conversions` | 5 | `order_id, campaign_id, qualified_cents, status, updated_at` |
| `u-shanque-ads` | `commerce_receipts` | 4 | `event_id, order_id, outcome, processed_at` |
