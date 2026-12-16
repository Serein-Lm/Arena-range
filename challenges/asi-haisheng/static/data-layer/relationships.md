# Data, API & Shared Parameter Relationships — 海盛证券核心交易与风控清算平台 (`haisheng`)

- **Extracted Server Business APIs**: **41** (`health_or_metrics`: 8, `client_or_step_call`: 0, total records: 49; full grep index: `data-layer/apis.jsonl`)
- **Extracted Authoritative Tables**: 21 (full grep index: `data-layer/tables.jsonl`)
- **Cross-Business Shared Parameters**: 9 (`data-layer/shared_params.yaml`)
- **Async Events / Workers / Timers**: 17 (`data-layer/events.jsonl`)

## Cross-Business Shared Parameters

| Parameter | Components | Participating Services | Provenance |
|---|---:|---|---|
| `account_no` | 6 | `u-haisheng-app, u-haisheng-archive, u-haisheng-ledgerdb, u-haisheng-mid, u-haisheng-oa, u-haisheng-vault` | `kb/components/u-haisheng-app.yaml:L115` |
| `archive_doc_id` | 5 | `u-haisheng-app, u-haisheng-ledgerdb, u-haisheng-mid, u-haisheng-oa, u-haisheng-vault` | `kb/components/u-haisheng-app.yaml:L198` |
| `custody_receipt_no` | 3 | `u-haisheng-ledgerdb, u-haisheng-mid, u-haisheng-vault` | `kb/components/u-haisheng-ledgerdb.yaml:L159` |
| `doc_id` | 6 | `u-haisheng-app, u-haisheng-archive, u-haisheng-ledgerdb, u-haisheng-mid, u-haisheng-oa, u-haisheng-vault` | `kb/components/u-haisheng-app.yaml:L114` |
| `kyc_batch_no` | 2 | `u-haisheng-app, u-haisheng-ledgerdb` | `kb/components/u-haisheng-app.yaml:L189` |
| `order_id` | 4 | `u-haisheng-app, u-haisheng-ledgerdb, u-haisheng-mid, u-haisheng-oa` | `kb/components/u-haisheng-app.yaml:L223` |
| `policy_commit_id` | 5 | `u-haisheng-app, u-haisheng-ledgerdb, u-haisheng-mid, u-haisheng-oa, u-haisheng-policy` | `kb/components/u-haisheng-app.yaml:L129` |
| `settlement_batch` | 4 | `u-haisheng-ledgerdb, u-haisheng-mid, u-haisheng-oa, u-haisheng-vault` | `kb/components/u-haisheng-ledgerdb.yaml:L137` |
| `symbol` | 4 | `u-haisheng-app, u-haisheng-ledgerdb, u-haisheng-market, u-haisheng-mid` | `kb/components/u-haisheng-app.yaml:L136` |

## Authoritative Database Entities (Top 80)

| Component | Table | Columns | Key Fields |
|---|---|---:|---|
| `u-haisheng-ledgerdb` | `trading.accounts` | 6 | `account_no, holder, cash_cents, frozen_cents, active, signing_key` |
| `u-haisheng-ledgerdb` | `trading.positions` | 4 | `account_no, symbol, shares, frozen` |
| `u-haisheng-ledgerdb` | `trading.opening_assets` | 3 | `account_no, asset, units` |
| `u-haisheng-ledgerdb` | `trading.orders` | 16 | `order_id, account_no, idempotency_key, body_hash, symbol, side, quantity, price_cents` |
| `u-haisheng-ledgerdb` | `trading.order_sync_outbox` | 5 | `order_id, policy_commit_id, attempts, due_at, delivered_at` |
| `u-haisheng-ledgerdb` | `audit.policy_decisions` | 4 | `order_id, review_round, policy_commit_id, snapshot` |
| `u-haisheng-ledgerdb` | `trading.executions` | 5 | `execution_id, order_id, quantity, price_cents, executed_at` |
| `u-haisheng-ledgerdb` | `clearing.ledger_entries` | 12 | `ledger_entry_id, execution_id, settlement_batch, account_no, order_id, symbol, side, quantity` |
| `u-haisheng-ledgerdb` | `clearing.margin_loans` | 7 | `loan_id, order_id, account_no, principal_cents, financing_bps, status, created_at` |
| `u-haisheng-ledgerdb` | `clearing.batches` | 11 | `settlement_batch, account_no, orders, gross_cents, fee_cents, buy_payable_cents, sell_receivable_cents, net_cents` |
| `u-haisheng-ledgerdb` | `audit.documents` | 8 | `doc_id, owner, category, account_no, object_key, sha256, status, created_at` |
| `u-haisheng-ledgerdb` | `trading.ca_applications` | 6 | `kyc_batch_no, account_no, archive_doc_id, sha256, version, created_at` |
| `u-haisheng-ledgerdb` | `trading.eipo_orders` | 7 | `account_no, idempotency_key, eipo_code, shares, financing_bps, amount_cents, policy_commit_id` |
| `u-haisheng-ledgerdb` | `trading.ir_placements` | 5 | `placement_id, account_no, idempotency_key, allocated_shares, price_cents` |
| `u-haisheng-ledgerdb` | `clearing.daily_reports` | 3 | `trade_day, archive_doc_id, sha256` |
| `u-haisheng-ledgerdb` | `audit.oa_workflow_events` | 7 | `order_id, review_round, account_no, policy_commit_id, archive_doc_id, decision, recorded_at` |
| `u-haisheng-ledgerdb` | `audit.vault_audit_log` | 5 | `settlement_batch, custody_receipt_no, net_cents, archive_doc_id, recorded_at` |
| `u-haisheng-ledgerdb` | `audit.mid_reconcile_log` | 5 | `settlement_batch, expected_cents, actual_cents, balanced, recorded_at` |
| `u-haisheng-ledgerdb` | `audit.worker_heartbeats` | 3 | `id, worker, recorded_at` |
| `u-haisheng-ledgerdb` | `trading.trade_feed_outbox` | 4 | `id, payload, sent_at, created_at` |
| `u-haisheng-policy` | `releases` | 4 | `id, sha, review, approved_at` |
