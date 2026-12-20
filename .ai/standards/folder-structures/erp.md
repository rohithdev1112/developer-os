# Folder Structure Blueprint: ERP Domain (Multi-Tenant, Transactional Integrity)

> **Scope:** Modular monolith architecture for enterprise ERP subsystems (Master Data, Inventory/WMS, Procurement, Sales/Fulfillment, Manufacturing/BOM, Double-Entry Accounting, Approvals, Compliance).

---

## 1. Canonical Module Layout

```text
erp-platform/src/
├── bootstrap/
├── config/
├── shared/
│   ├── kernel/                               # TenantId, CompanyId, Money, Quantity (decimal), UnitOfMeasure
│   ├── approvals/                            # Reusable multi-step approval state machine port
│   ├── numbering/                            # Gapless fiscal-year document sequence allocator (advisory lock)
│   └── outbox/                               # Transactional Outbox + idempotent event bus
└── modules/
    ├── identity/                             # Tenants, Legal Entities (Companies), Branches, RBAC/SoD
    ├── master-data/                          # Items/SKUs, Vendors, Customers, Warehouses, UoM, Chart of Accounts
    ├── procurement/                          # Requisitions -> Purchase Orders -> Goods Receipts (GRN) -> 3-Way Match
    ├── inventory/                            # Stock Ledger (immutable moves!), Lots/Serials, Warehouse Transfers, Counts
    ├── sales-fulfillment/                    # Quotes -> Sales Orders -> Pick/Pack/Ship -> Delivery Notes -> Returns
    ├── accounting/                           # Double-entry GL Journal Entries, Fiscal Periods, AP/AR sub-ledgers, Trial Balance
    ├── tax-compliance/                       # Versioned tax rules, e-invoicing adapters (ACL), statutory exports
    ├── reporting/                            # Read-only CQRS projections (Stock Valuation, Aging, P&L, Balance Sheet)
    └── audit/                                # Immutable compliance log + document attachment vault
```

Inside `modules/inventory/` (illustrating immutable stock ledger):
```text
modules/inventory/
├── index.ts
├── domain/
│   ├── stock-movement.entity.ts              # Append-only IN/OUT/TRANSFER/ADJUSTMENT entry
│   ├── stock-reservation.aggregate.ts        # Soft/hard allocations preventing overselling
│   ├── stock-costing.policy.ts               # FIFO / Weighted Average costing strategy
│   └── value-objects/                        # Quantity (fixed decimal), Sku, WarehouseBinId
├── application/
│   ├── commands/                             # ReceiveGoods, ReserveStock, ShipOrder, PostStockAdjustment
│   └── queries/                              # GetOnHandBalance, GetStockValuationReport
├── infrastructure/
│   └── persistence/                          # SELECT ... FOR UPDATE / optimistic locks on balance rows
└── presentation/
```

---

## 2. ERP Non-Negotiable Invariants

| Domain Rule | Enforcement Mechanism |
|---|---|
| **Immutable Posted Documents** | Once `POSTED` / `APPROVED`, POs, GRNs, Shipments, and Journal Entries are **never updated or deleted** — corrections create linked **reversal/credit/adjustment** entries. |
| **Double-Entry Balance** | Every `JournalEntry` enforces `SUM(debits) === SUM(credits)` per currency inside both Domain Aggregate AND DB trigger/constraint. |
| **Fiscal Period Locks** | Reject any posting dated inside a `CLOSED` accounting period (`PeriodClosedError`). |
| **No Overselling / Negative Stock Races** | Guard stock decrements with atomic conditional update (`WHERE on_hand - reserved >= $qty`) or ordered row locks (`ORDER BY item_id, warehouse_id FOR UPDATE` to prevent deadlocks!). |
| **Segregation of Duties (SoD)** | Enforce server-side policy: creator of a Purchase Order / Vendor / Journal Entry **cannot** self-approve above threshold. |
| **Gapless Statutory Numbering** | Allocate legal invoice/voucher numbers using per-`(tenant, company, doc_type, fiscal_year)` transaction row lock or `pg_advisory_xact_lock` (never `SERIAL`). |
| **Fixed-Precision Quantities & Rates** | Store unit prices, FX rates, and fractional quantities (kg, liters) in `NUMERIC(19, 6)` — never IEEE-754 floats. |
| **3-Way Match** | AP Invoice posting validates tolerances across **PO <-> Goods Receipt (GRN) <-> Vendor Bill**. |

---

## 3. Verification Checklist

- [ ] Posted ledgers (Inventory moves + GL Journals) have zero `UPDATE`/`DELETE` SQL paths in production role permissions where applicable.
- [ ] Concurrent stock reservation stress test proves zero negative stock / double-allocation under parallel requests.
- [ ] Deadlock prevention: multi-line locks acquired in deterministic sorted key order.
- [ ] Segregation of Duties (SoD) tested: requester attempting to approve own document returns `403 Forbidden`.
- [ ] Fiscal period close blocks backdated postings atomically.
- [ ] Trial Balance property test confirms `SUM(debits) === SUM(credits)` across every posted batch.
