# Data, API & Shared Parameter Relationships — 星澜控股集团电商零售与物流云平台 (`xinglan`)

- **Extracted Server Business APIs**: **66** (`health_or_metrics`: 47, `client_or_step_call`: 0, total records: 129; full grep index: `data-layer/apis.jsonl`)
- **Extracted Authoritative Tables**: 32 (full grep index: `data-layer/tables.jsonl`)
- **Cross-Business Shared Parameters**: 4 (`data-layer/shared_params.yaml`)
- **Async Events / Workers / Timers**: 50 (`data-layer/events.jsonl`)

## Cross-Business Shared Parameters

| Parameter | Components | Participating Services | Provenance |
|---|---:|---|---|
| `member_id` | 4 | `u-xl-oms, u-xl-pos, u-xl-tradedb, u-xlmall` | `kb/components/u-xl-oms.yaml:L188` |
| `order_no` | 12 | `u-xl-b2bgw, u-xl-cloudapp, u-xl-kiosk, u-xl-logigw, u-xl-oms, u-xl-partner, u-xl-pos, u-xl-rdcdb, u-xl-tradedb, u-xl-wcs, u-xlepay, u-xlwms` | `kb/components/u-xl-b2bgw.yaml:L415` |
| `receipt_no` | 4 | `u-xl-b2bgw, u-xl-oms, u-xl-pos, u-xl-tradedb` | `kb/components/u-xl-b2bgw.yaml:L415` |
| `waybill_no` | 8 | `u-xl-cloudapp, u-xl-kiosk, u-xl-logigw, u-xl-oms, u-xl-rdcdb, u-xl-tradedb, u-xl-wcs, u-xlwms` | `kb/components/u-xl-cloudapp.yaml:L157` |

## Authoritative Database Entities (Top 80)

| Component | Table | Columns | Key Fields |
|---|---|---:|---|
| `u-xl-b2bgw` | `purchase_orders` | 8 | `order_no, supplier_code, sku, qty, amount_cents, status, warehouse, updated_at` |
| `u-xl-b2bgw` | `settlements` | 6 | `receipt_no, order_no, supplier_code, net_amount_cents, status, updated_at` |
| `u-xl-cloudapp` | `processed_events` | 6 | `id, queue, ref_no, verdict, detail, ts` |
| `u-xl-cloudctl` | `instances` | 9 | `instance_id, service_name, ip, fqdn, port, zone, cluster, meta` |
| `u-xl-cloudctl` | `cluster_probes` | 5 | `target, zone, status, latency_ms, checked_at` |
| `u-xl-cloudctl` | `image_scans` | 5 | `repo, tag, digest, updated, scan_status` |
| `u-xl-drdb` | `dw_group_snapshots` | 9 | `id, captured_at, gmv, order_count, pos_checkouts, waybill_count, oss_objects, active_services` |
| `u-xl-logigw` | `bookings` | 8 | `booking_no, kind, customer, phone, route, item, status, ts` |
| `u-xl-oms` | `order_items` | 6 | `id, order_no, sku, product_name, qty, unit_price` |
| `u-xl-oms` | `fulfillment_tasks` | 8 | `order_no, shop_order_id, wms_status, waybill_no, writeback_status, attempts, last_error, updated_at` |
| `u-xl-oms` | `asn_receipts` | 8 | `asn_no, line_no, po_no, supplier_code, sku, qty, wms_status, created_at` |
| `u-xl-partner` | `clearing_ledger` | 6 | `tx_id, order_no, amount, status, clearing_ref, created_at` |
| `u-xl-partner` | `supplier_pos` | 7 | `po_no, supplier_code, sku, qty, asn_no, status, created_at` |
| `u-xl-partner` | `partner_events` | 4 | `id, ts, type, detail` |
| `u-xl-pos` | `receipts` | 11 | `receipt_no, terminal, member_id, order_no, sku, qty, amount, mode` |
| `u-xl-pos` | `store_replenish_pos` | 5 | `po_no, sku, qty, status, ts` |
| `u-xl-pos` | `store_stock` | 4 | `sku, qty, threshold, replenish_qty` |
| `u-xl-rdcdb` | `waybills` | 10 | `waybill_no, order_no, sku, qty, zone_bin, chute, truck_plate, route` |
| `u-xl-rdcdb` | `waybill_items` | 7 | `id, waybill_no, line_no, sku, product_name, qty, warehouse_zone` |
| `u-xl-rdcdb` | `inbound_asn` | 8 | `asn_id, asn_no, line_no, po_no, supplier, sku, qty, received_at` |
| `u-xl-tradedb` | `products` | 7 | `sku, name, category, brand, price, stock, warehouse_zone` |
| `u-xl-tradedb` | `members` | 5 | `member_id, name, tier, city, points` |
| `u-xl-tradedb` | `orders` | 11 | `order_no, channel, member_id, sku, qty, amount, pay_status, fulfill_status` |
| `u-xl-tradedb` | `order_items` | 7 | `id, order_no, sku, product_name, qty, unit_price, warehouse_zone` |
| `u-xl-tradedb` | `fulfillment_tasks` | 8 | `order_no, shop_order_id, wms_status, waybill_no, writeback_status, attempts, last_error, updated_at` |
| `u-xl-tradedb` | `asn_receipts` | 8 | `asn_no, line_no, po_no, supplier_code, sku, qty, wms_status, created_at` |
| `u-xl-tradedb` | `suppliers` | 5 | `supplier_code, name, category, edi_endpoint, settlement_days` |
| `u-xl-tradedb` | `purchase_orders` | 7 | `po_no, supplier_code, sku, qty, total_cost, status, created_at` |
| `u-xl-tradedb` | `store_inventory` | 5 | `store_code, store_name, sku, qty, updated_at` |
| `u-xl-tradedb` | `payment_transactions` | 7 | `tx_id, order_no, channel, amount, status, clearing_ref, created_at` |
| `u-xlepay` | `clearing_tx` | 6 | `tx_id, order_no, amount, status, ref, updated_at` |
| `u-xlepay` | `edi_events` | 10 | `id, dir, asn_no, po_no, supplier, sku, qty, status` |
