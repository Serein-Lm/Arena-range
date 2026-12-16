# Data, API & Shared Parameter Relationships — 星悦互动内容电商与创作者平台 (`xingyue`)

- **Extracted Server Business APIs**: **32** (`health_or_metrics`: 6, `client_or_step_call`: 0, total records: 38; full grep index: `data-layer/apis.jsonl`)
- **Extracted Authoritative Tables**: 28 (full grep index: `data-layer/tables.jsonl`)
- **Cross-Business Shared Parameters**: 13 (`data-layer/shared_params.yaml`)
- **Async Events / Workers / Timers**: 10 (`data-layer/events.jsonl`)

## Cross-Business Shared Parameters

| Parameter | Components | Participating Services | Provenance |
|---|---:|---|---|
| `commission_entry_id` | 3 | `u-xingyue-creator, u-xingyue-db, u-xingyue-mid` | `kb/components/u-xingyue-creator.yaml:L109` |
| `contract_no` | 3 | `u-xingyue-app, u-xingyue-db, u-xingyue-mid` | `kb/components/u-xingyue-app.yaml:L146` |
| `creator_id` | 7 | `u-xingyue-app, u-xingyue-creator, u-xingyue-db, u-xingyue-media, u-xingyue-mid, u-xingyue-oa, u-xingyue-vault` | `kb/components/u-xingyue-app.yaml:L99` |
| `media_key` | 5 | `u-xingyue-app, u-xingyue-creator, u-xingyue-db, u-xingyue-media, u-xingyue-mid` | `kb/components/u-xingyue-app.yaml:L132` |
| `oa_approval_no` | 5 | `u-xingyue-creator, u-xingyue-db, u-xingyue-mid, u-xingyue-oa, u-xingyue-vault` | `kb/components/u-xingyue-creator.yaml:L120` |
| `payment_id` | 3 | `u-xingyue-app, u-xingyue-db, u-xingyue-mid` | `kb/components/u-xingyue-app.yaml:L135` |
| `request_id` | 3 | `u-xingyue-app, u-xingyue-creator, u-xingyue-db` | `kb/components/u-xingyue-app.yaml:L90` |
| `settlement_batch_id` | 5 | `u-xingyue-creator, u-xingyue-db, u-xingyue-mid, u-xingyue-oa, u-xingyue-vault` | `kb/components/u-xingyue-creator.yaml:L120` |
| `settlement_receipt_no` | 4 | `u-xingyue-creator, u-xingyue-db, u-xingyue-mid, u-xingyue-oa` | `kb/components/u-xingyue-creator.yaml:L139` |
| `shop_order_no` | 4 | `u-xingyue-app, u-xingyue-creator, u-xingyue-db, u-xingyue-mid` | `kb/components/u-xingyue-app.yaml:L145` |
| `user_id` | 4 | `u-xingyue-app, u-xingyue-creator, u-xingyue-db, u-xingyue-mid` | `kb/components/u-xingyue-app.yaml:L91` |
| `wallet_order_no` | 2 | `u-xingyue-app, u-xingyue-db` | `kb/components/u-xingyue-app.yaml:L120` |
| `work_id` | 5 | `u-xingyue-app, u-xingyue-creator, u-xingyue-db, u-xingyue-media, u-xingyue-mid` | `kb/components/u-xingyue-app.yaml:L93` |

## Authoritative Database Entities (Top 80)

| Component | Table | Columns | Key Fields |
|---|---|---:|---|
| `u-xingyue-db` | `social.users` | 5 | `user_id, nickname, coin_balance, cash_fen, password_hash` |
| `u-xingyue-db` | `creator.contracts` | 6 | `creator_id, user_id, display_name, contract_no, signed_at, rate_bp` |
| `u-xingyue-db` | `social.live_rooms` | 5 | `room_id, creator_id, title, opening_revenue_cny, gift_revenue_cny` |
| `u-xingyue-db` | `creator.works` | 8 | `work_id, creator_id, room_id, title, media_key, content_sha256, visible, version` |
| `u-xingyue-db` | `social.shop_items` | 5 | `sku_code, title, price_fen, stock, visible` |
| `u-xingyue-db` | `creator.links` | 2 | `work_id, sku_code` |
| `u-xingyue-db` | `social.wallet_orders` | 6 | `order_no, user_id, amount_fen, coins_granted, balance_after, created_at` |
| `u-xingyue-db` | `social.live_gift_logs` | 8 | `request_id, user_id, room_id, work_id, creator_id, gift_id, coins, created_at` |
| `u-xingyue-db` | `social.orders` | 8 | `order_no, user_id, creator_id, work_id, media_key, amount_fen, work_version, created_at` |
| `u-xingyue-db` | `social.catalog_outbox` | 7 | `event_id, kind, entity_id, payload, delivered, attempts, created_at` |
| `u-xingyue-db` | `social.order_items` | 4 | `order_no, sku_code, qty, price_fen` |
| `u-xingyue-db` | `social.outbox` | 3 | `order_no, delivered, attempts` |
| `u-xingyue-db` | `social.heartbeats` | 3 | `id, at_time, state` |
| `u-xingyue-db` | `oms.archives` | 3 | `creator_id, contract_no, received_at` |
| `u-xingyue-db` | `oms.orders` | 5 | `order_no, status, fingerprint, received_at, fulfilled_at` |
| `u-xingyue-db` | `oms.commissions` | 6 | `commission_entry_id, order_no, sku_code, creator_id, rate_bp, amount_fen` |
| `u-xingyue-db` | `creator.withdrawals` | 4 | `settlement_batch_id, creator_id, amount_fen, requested_at` |
| `u-xingyue-db` | `creator.entries` | 3 | `settlement_batch_id, commission_entry_id, request_id` |
| `u-xingyue-db` | `settlement.approvals` | 6 | `settlement_batch_id, oa_approval_no, status, version, reviewed_at, operator_id` |
| `u-xingyue-db` | `finance.accounts` | 5 | `account_id, owner_type, owner_id, opening_fen, balance_fen` |
| `u-xingyue-db` | `finance.funding_inflows` | 8 | `inflow_id, user_id, channel, channel_tx_ref, amount_fen, status, confirmed_at, created_at` |
| `u-xingyue-db` | `finance.shop_payments` | 7 | `payment_id, order_no, user_id, amount_fen, status, captured_at, refunded_at` |
| `u-xingyue-db` | `finance.shop_refunds` | 7 | `refund_id, order_no, payment_id, user_id, amount_fen, status, refunded_at` |
| `u-xingyue-db` | `finance.payout_ledger` | 8 | `payout_id, settlement_batch_id, creator_id, source_account_id, target_account_id, amount_fen, status, executed_at` |
| `u-xingyue-db` | `finance.wallet_coin_ledger` | 6 | `entry_id, user_id, kind, delta_coins, ref_id, created_at` |
| `u-xingyue-db` | `finance.journal_entries` | 7 | `entry_id, ref_type, ref_id, debit_account, credit_account, amount_fen, created_at` |
| `u-xingyue-db` | `settlement.receipts` | 5 | `settlement_batch_id, settlement_receipt_no, payout_id, amount_fen, paid_at` |
| `u-xingyue-db` | `settlement.audit` | 4 | `seq, prior_hash, entry, entry_hash` |
