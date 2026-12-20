# ERP Reference Architecture

Production blueprint for modular ERP systems covering **Order-to-Cash (O2C)**, **Procure-to-Pay (P2P)**, **Inventory & Warehousing**, **Bill of Materials (BOM)**, **Approval Workflows**, and **Fiscal Period Control**.

---

## 1. End-to-End Domain Flow

```mermaid
flowchart LR
    subgraph P2P["Procure-to-Pay"]
        pr["Purchase Requisition"] --> po["Purchase Order (Approved)"]
        po --> grn["Goods Receipt Note (GRN)"]
        grn --> bill["Vendor Bill (3-Way Match)"]
        bill --> ap["AP Payment / Ledger"]
    end

    subgraph INV["Inventory Ledger (Immutable)"]
        stock["stock_movements (Qty Delta, Lot/Serial, Bin, Cost)"]
    end

    subgraph O2C["Order-to-Cash"]
        so["Sales Order"] --> alloc["Stock Reservation"]
        alloc --> dn["Delivery Note / Shipment"]
        dn --> inv["Customer Invoice"]
        inv --> ar["AR Receipt / Ledger"]
    end

    grn -- "+ qty" --> stock
    dn -- "- qty" --> stock
    alloc -. "hold qty" .-> stock
    ap --> gl[("Double-Entry General Ledger")]
    ar --> gl
    stock -- "COGS / Valuation" --> gl
```

---

## 2. Core ERP Invariants (Never Violate)

1. **Inventory Is an Append-Only Ledger, Not a Mutable Counter:**
   - Never run `UPDATE products SET qty = qty - 5` as the source of truth.
   - Insert signed entries into `inventory_movements` (`+receipt`, `-shipment`, `+/-adjustment`, `transfer_out`/`transfer_in` pair). Maintain `inventory_balances` strictly as a transactionally updated projection/snapshot keyed by `(tenant_id, warehouse_id, bin_id, item_id, lot_id)` and reconciled periodically against `SUM(movements)`.
2. **Prevent Negative Oversell Under Concurrency:**
   - Lock the balance row with `SELECT ... FOR UPDATE` in deterministic ascending key order `(warehouse_id, item_id, lot_id)` to prevent deadlocks, verify `on_hand - reserved >= requested` (unless warehouse explicitly enables backorder policy), then commit movement + reservation release atomically.
3. **Document Immutability After Posting:**
   - Lifecycle: `DRAFT` → `PENDING_APPROVAL` → `APPROVED` → `POSTED` → `REVERSED`/`CLOSED`.
   - Once `POSTED`, a document's quantities, taxes, unit prices, and currency are **locked**. Corrections use reversal documents (Credit Note, Return Authorization, Adjustment Voucher) preserving full audit lineage.
4. **Sequential Gap-Free Document Numbering (Where Legally Required):**
   - Allocate invoice/voucher numbers using a per-`(tenant_id, legal_entity_id, doc_type, fiscal_year)` counter row with row-level lock inside the posting transaction—never `SELECT MAX(number) + 1`, and never use DB `SERIAL`/`SEQUENCE` where legal rules prohibit gaps on rolled-back drafts.
5. **Closed Fiscal Periods Reject Backdated Postings:**
   - Every posting checks `fiscal_periods.status = 'OPEN'` for `(tenant_id, legal_entity_id, posting_date)`. Closed periods reject mutations unless formally reopened via dual-approval audit workflow.
6. **Exact Fixed-Precision Quantities & Costs:**
   - Prices, unit costs, taxes, and discounts use `NUMERIC(20, 6)` or integer minor units (`BIGINT`) with explicit rounding rules (currency-defined scale). Quantities use `NUMERIC(18, 6)` to handle fractional UOM (kg, meters, liters).

---

## 3. Three-Way Matching & Approval Engine

- **3-Way Match (P2P):** Before posting a vendor bill, compare `PO` vs `GRN` vs `Vendor Bill` across item, quantity, and unit price within configured tolerance bands (e.g., `±0.5%` or `±$5.00`). Exceptions route automatically to an approval queue.
- **Policy-Driven Approvals:** Store rules declaratively (document type, amount threshold, department, cost center, segregation-of-duties rule: **creator cannot be final approver**). Record every decision with actor, timestamp, comment, and snapshot hash of the document state approved.

---

## 4. Valuation & Multi-Entity Considerations

- **Costing Methods:** Declare per item/legal entity (`FIFO`, `Weighted Average Cost`, `Standard Cost`) via an ADR; persist `unit_cost_snapshot` on every outbound movement so historical COGS never shifts when later POs arrive.
- **Multi-Currency & Inter-Company:** Store transaction currency, functional/base currency, exact `fx_rate`, and `fx_rate_source/date` on every posted line. Realized/unrealized FX gains/losses post to dedicated GL accounts.
- **Master Data Versioning:** Item UOM conversions, BOM revisions, and tax rules carry `effective_from` / `effective_to` dates so historical orders remain reproducible.

---

## 5. Scalability Patterns

- Separate heavy analytical/ERP reports (aged AP/AR, trial balance, stock valuation roll-up) onto read replicas and pre-aggregated nightly/incremental snapshot tables.
- Stream ERP events to BI/data warehouses via outbox; avoid multi-minute OLTP locking queries on primary write nodes.
- Partition `inventory_movements` and `journal_lines` by fiscal year or month once rows exceed tens of millions.

See [ERP Domain Rules](../.ai/domains/erp.md), [Billing & Double-Entry Ledger](./billing-ledger-architecture.md), and [CRM/ERP Compliance Checklist](../checklists/crm-erp-compliance.md).
