# ERP Domain Engineering Specification

> **Scope:** Enterprise Resource Planning — Procurement (P2P), Order-to-Cash (O2C), Inventory & Multi-Warehouse Stock Ledger, Manufacturing/BOM, Approvals, Audit Trails, and Accounting Integration.  
> **Companion Specs:** [billing.md](./billing.md) · [crm.md](./crm.md) · [database-integration.md](../backend/database-integration.md)

---

## 1. Fundamental ERP Design Laws

1. **Stock is an immutable append-only ledger, NEVER a mutable counter alone.** Never adjust `quantity_on_hand` without appending an immutable `stock_ledger_entries` movement row (`receipt`, `shipment`, `reservation`, `adjustment`, `transfer_out`, `transfer_in`, `return`, `scrap`). Maintain a materialized `inventory_balances` projection updated **atomically in the same transaction** for fast reads, and reconcile periodically (`SUM(ledger) === balance`).
2. **Separate Physical vs Available Stock:**
   `available_qty = on_hand_qty - reserved_qty - quarantine_qty`. Prevent overselling with atomic conditional updates or `SELECT ... FOR UPDATE` inside sorted SKU lock order (prevents deadlocks on multi-line orders!).
3. **Never delete or silently overwrite posted documents.** Goods Receipts (GRN), Sales Orders (confirmed), Purchase Orders (approved), Stock Transfers, and Journal Entries are legally auditable. Correct mistakes exclusively via **reversing/compensating documents** (Return to Vendor, Credit Memo, Adjustment Voucher) linked to the original.
4. **Explicit Unit-of-Measure (UoM) conversions:** Store SKU base UoM + integer/fixed `NUMERIC(18, 6)` conversion factors (`1 box = 12 each`). Never sum mixed units!
5. **Exact costing & decimal math:** Store quantities in `NUMERIC(18, 6)` and unit costs/amounts in `BIGINT` minor units or `NUMERIC(20, 6)` (for FIFO/LIFO/Weighted Average Cost layers). Zero IEEE-754 floats.

---

## 2. Core Bounded Contexts & Data Model

```text
Master Data          → Items/SKUs, UoM, Categories, Warehouses, Bins/Locations, Vendors, Customers, Tax Codes
Procure-to-Pay (P2P) → Purchase Requisition → Approval → Purchase Order → GRN → Vendor Bill → AP Payment
Order-to-Cash (O2C)  → Sales Order → Stock Reservation → Pick/Pack/Ship (DN) → AR Invoice → Receipt
Inventory & Costing  → Immutable Stock Ledger, Reservations, Lot/Serial Tracking, Cost Layers (FIFO/WAC), Cycle Counts
Approvals Engine     → Multi-step threshold-based approval matrices (amount, department, role)
General Ledger Link  → Automated balanced posting rules for GRN accrual, COGS, inventory asset, AR/AP
```

| Table | Key Invariants |
|---|---|
| `items` | `tenant_id`, `id`, `sku` (`UNIQUE (tenant_id, sku)`), `item_type` (`stock | service | kit | manufactured`), `base_uom_id`, `tracking_mode` (`none | lot | serial`), `costing_method` (`fifo | wac`) |
| `warehouses` & `locations` | Hierarchical bins (`warehouse → zone → bin`), `is_sellable`, `is_quarantine` |
| `inventory_balances` | PK `(tenant_id, item_id, location_id, lot_id_coalesced)`, `on_hand_qty NUMERIC(18,6) CHECK (>= 0)` (unless explicitly enabled backorder policy), `reserved_qty CHECK (<= on_hand_qty)`, `version` |
| `stock_ledger_entries` | **Append-only** (no UPDATE/DELETE grants!): `id`, `tenant_id`, `item_id`, `location_id`, `lot_id`, `serial_no`, `movement_type`, `qty_delta NUMERIC(18,6)`, `unit_cost NUMERIC(20,6)`, `source_doc_type`, `source_doc_id`, `idempotency_key UNIQUE`, `posted_at`, `posted_by` |
| `purchase_orders` / `po_lines` | `po_number` gapless per FY, status machine, `ordered_qty`, `received_qty CHECK (<= ordered_qty * tolerance)`, `billed_qty` |
| `goods_receipts` / `grn_lines` | Linked to `po_line_id`; supports partial receipts & inspection quarantine |
| `sales_orders` / `so_lines` | Linked to customer; `ordered_qty`, `reserved_qty`, `shipped_qty`, `invoiced_qty` |
| `approval_requests` | `entity_type`, `entity_id`, `rule_id`, `required_step`, `current_step`, `status`, immutable `approval_decisions` |

---

## 3. Three-Way Matching & Document State Machines

```mermaid
stateDiagram-v2
  [*] --> Draft
  Draft --> PendingApproval : submit
  PendingApproval --> Approved : approve_all_steps
  PendingApproval --> Rejected : reject(reason)
  Rejected --> Draft : revise
  Approved --> PartiallyReceived : post_grn_partial
  Approved --> Received : post_grn_full
  PartiallyReceived --> Received : post_grn_remaining
  Approved --> Canceled : cancel(if_no_receipts)
  PartiallyReceived --> Closed : short_close(reason)
  Received --> Closed : three_way_matched
```

### Mandatory 3-Way Match (Accounts Payable Fraud Control)
Before approving a **Vendor Bill** for payout, enforce automated tolerance checking across:
1. **Purchase Order** (what was authorized: qty × agreed unit price)
2. **Goods Receipt Note (GRN)** (what physically arrived & passed QC)
3. **Vendor Invoice / Bill** (what the vendor billed)
Block auto-approval and route to exception review if price or quantity variance exceeds tenant-configured tolerance (e.g., `±1%` or `$10`).

---

## 4. Concurrency, Segregation of Duties & Security

- **Sorted lock ordering:** When reserving or shipping a 20-line order, sort `item_id, location_id` lexicographically before executing `SELECT ... FOR UPDATE` on `inventory_balances`. Eliminates classic AB/BA deadlocks under peak fulfillment load!
- **Segregation of Duties (SoD — SOX Compliance):** Prevent the same user from both **creating & approving** a PO above threshold, or **receiving goods & approving vendor payout**. Enforce in policy engine + log overrides (if ever permitted for micro-businesses) with elevated audit severity.
- **Fiscal Period Lock:** Reject back-dated inventory or GL postings into a closed accounting period (`period_status = 'closed'`). Force adjustment into the next open period.
- **Serial & Lot Traceability:** For pharma/food/electronics, enforce unique serial numbers (`UNIQUE (tenant_id, item_id, serial_no)`) and FEFO (First Expired, First Out) picking suggestions with recall-traceability queries (`lot → all shipped customers`).

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Two orders simultaneously claim last unit in stock | `FOR UPDATE` on sorted `inventory_balances` + `CHECK (reserved_qty <= on_hand_qty)`. |
| Deadlock on multi-SKU order checkout | Canonical lexicographical lock ordering + retry helper on PG `40P01`. |
| Unexplained inventory shrinkage / phantom stock | Append-only `stock_ledger_entries` + daily balance-vs-ledger reconciliation job + cycle count variance workflows. |
| Duplicate GRN/shipment double-posts inventory | Mandatory `Idempotency-Key` + unique `(tenant_id, source_doc_type, source_doc_id, line_id)`. |
| Insider PO fraud (self-approval) | Server-side Segregation of Duties policy checking `creator_id !== approver_id`. |
| Slow BOM explosion / inventory report | Materialized views / read replica CTEs with cycle detection guard on BOM trees. |

---

## 6. REST API & UX Boundaries

- **Key Endpoints:** `GET/POST /api/v1/items`, `GET /api/v1/inventory/balances`, `POST /api/v1/inventory/adjustments`, `POST /api/v1/inventory/transfers`, `POST /api/v1/purchase-orders/{id}/submit`, `POST /api/v1/purchase-orders/{id}/receive`, `POST /api/v1/sales-orders/{id}/reserve`, `POST /api/v1/sales-orders/{id}/ship`, `POST /api/v1/approvals/{id}/decide`.
- **UX Standards:** Keyboard-first dense line-item grids (Tab/Enter entry, barcode scanner HID support on warehouse screens), sticky totals, clear variance badges on 3-way match screens, printable pick-lists/GRNs/PO PDFs generated asynchronously in worker, explicit approval audit timeline drawer.
