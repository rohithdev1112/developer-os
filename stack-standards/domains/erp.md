# ERP Domain Stack Standard

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [README.md](../../.ai/standards/README.md).  
> **Canonical Domain Specs:** [erp.md](../../.ai/domains/erp.md) · [folder-structures/erp.md](../../.ai/standards/folder-structures/erp.md) · [double-entry-ledger.md](../../.ai/database/double-entry-ledger.md) · [crm-erp-compliance.md](../../checklists/crm-erp-compliance.md)  
> **Scope:** Production execution standard for multi-tenant Enterprise Resource Planning systems covering master data, Procure-to-Pay (P2P), Order-to-Cash (O2C), immutable inventory & multi-warehouse stock ledgers, BOM/manufacturing, approvals, costing, and GL integration.

---

## 1. Folder Structure

```text
erp-platform/src/
├── bootstrap/                  # Composition root, container wiring, lifecycle hooks
├── config/                     # Schema-validated env, fiscal, and queue configuration
├── shared/
│   ├── kernel/                 # TenantId, LegalEntityId, Money, FixedDecimalQty, UoM
│   ├── approvals/              # Reusable threshold-based approval matrix port
│   ├── numbering/              # Gapless per-fiscal-year document sequence allocator
│   ├── outbox/                 # Transactional outbox relay and idempotent consumer store
│   └── audit/                  # Immutable append-only audit event writer
└── modules/
    ├── identity/               # Tenants, companies, branches, warehouses, RBAC & SoD policies
    ├── master-data/            # SKUs/items, UoM conversions, vendors, customers, tax codes
    ├── procurement/            # Requisitions, POs, Goods Receipts (GRN), 3-way match, AP bills
    ├── inventory/              # Append-only stock ledger, balances, reservations, lots/serials
    ├── manufacturing/          # BOMs, work orders, routings, yield/scrap accounting
    ├── sales-fulfillment/      # Sales orders, allocations, pick/pack/ship, delivery notes, returns
    ├── accounting/             # GL postings, fiscal periods, sub-ledgers, trial balance
    ├── reporting/              # CQRS read projections (valuation, aging, slow-movers)
    └── documents/              # Async PDF generation for POs, GRNs, pick-lists, packing slips
```

- Every module `MUST` follow vertical-slice layers (`domain/`, `application/`, `infrastructure/`, `presentation/`) with a single public `index.ts` facade per [folder-structure.md](../../.ai/standards/folder-structure.md).
- Cross-module reads `MUST` go through public query facades or read projections, never direct table imports from another module's `infrastructure/` layer.

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Domain entities / aggregates | `PascalCase` noun + layer suffix | `PurchaseOrder`, `StockLedgerEntry`, `GoodsReceipt` |
| Commands / use-cases | Imperative verb + business document | `ApprovePurchaseOrder`, `PostGoodsReceipt`, `ReserveOrderStock` |
| Document numbers | Prefix + fiscal year + gapless zero-padded sequence | `PO-FY26-000142`, `GRN-FY26-000891` |
| Stock movement types | `snake_case` directional verbs | `receipt`, `shipment`, `reservation`, `transfer_out`, `transfer_in`, `adjustment`, `scrap`, `return` |
| Domain events | `module.entity.past-tense.vN` | `procurement.grn.posted.v1`, `inventory.stock.reserved.v1` |
| DB tables & columns | `snake_case` plural tables, explicit `_qty`, `_minor`, `_uom_id` units | `stock_ledger_entries`, `on_hand_qty`, `unit_cost_numeric` |
| REST API routes | Versioned plural nouns + explicit action verbs for state transitions | `/api/v1/purchase-orders/{id}/receive` |

- Defer general casing and DB identifier rules to [naming.md](../../.ai/standards/naming.md) and [database/naming.md](../../.ai/database/naming.md).

---

## 3. Architecture

- **Immutable append-only stock ledger:** Inventory quantities `MUST` originate from immutable `stock_ledger_entries`. Materialized `inventory_balances` projections `MUST` update atomically inside the same database transaction and reconcile daily against ledger sums.
- **Physical vs. available stock separation:** Track `on_hand_qty`, `reserved_qty`, and `quarantine_qty` separately; compute `available_qty = on_hand_qty - reserved_qty - quarantine_qty` server-side.
- **Compensating documents only:** Once posted or approved, POs, GRNs, shipments, transfers, and GL journals `MUST NOT` be edited or deleted. Corrections `MUST` create linked reversing documents (Credit Memo, Return to Vendor, Adjustment Voucher).
- **Fixed-precision arithmetic & UoM normalization:** Quantities `MUST` use fixed decimal precision (`NUMERIC(18, 6)`); costs and monetary totals `MUST` use `BIGINT` minor units or `NUMERIC(20, 6)` for FIFO/WAC layers. Convert all line quantities to the SKU base UoM before summing or costing.
- **Three-way match gate:** AP Vendor Bill auto-approval `MUST` validate tolerances across Purchase Order, Goods Receipt Note (GRN), and Vendor Bill; variances beyond tenant policy route to exception queues.
- **Gapless fiscal numbering & period locks:** Allocate legal document numbers inside the committing transaction using row-locked counters per `(tenant_id, legal_entity_id, doc_type, fiscal_year)`. Reject postings targeting closed fiscal periods.
- **Deterministic multi-SKU locking:** Sort lock keys lexicographically by `(item_id, location_id, lot_id)` before acquiring row locks to eliminate AB/BA deadlocks on multi-line orders.
- **Reference docs:** [transactions.md](../../.ai/database/transactions.md), [schema-design.md](../../.ai/database/schema-design.md), and [api-standards.md](../../.ai/standards/api-standards.md).

---

## 4. Security Rules

- **Segregation of Duties (SoD):** Server-side policy `MUST` block the same user from creating and approving a PO above threshold, or receiving goods and approving the matching vendor payout. Log any policy-mandated micro-business exception with elevated audit severity.
- **Multi-tenant & legal-entity isolation:** Every table, query, cache key, attachment path, and queue payload `MUST` be scoped by `tenant_id` (and `legal_entity_id` where entities segregate books) per [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) and [multi-tenancy-rls.md](../../.ai/database/multi-tenancy-rls.md).
- **Append-only DB grants:** Runtime database roles `MUST` have `UPDATE` and `DELETE` revoked on `stock_ledger_entries`, `approval_decisions`, and posted journal tables per [database/security.md](../../.ai/database/security.md).
- **Warehouse/branch ABAC:** Restrict warehouse operators to assigned locations/branches; enforce server-side authorization on every mutation and report export per [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md).
- **Idempotency & replay defense:** Require `Idempotency-Key` headers and unique source-document constraints on GRN posting, stock reservation, shipment, and adjustment endpoints to prevent double-posting.
- **Document attachment safety:** Validate MIME/size/content signatures and serve PO/GRN/QC attachments via short-lived signed URLs from private object storage per [uploads.md](../../.ai/security/uploads.md).
- **Audit completeness:** Record actor ID, role snapshot, timestamp, correlation ID, source doc reference, and before/after reason codes for all state transitions, overrides, and period close/reopen events per [auditing.md](../../.ai/database/auditing.md).
- **Threat baseline:** Satisfy [owasp-top10.md](../../.ai/security/owasp-top10.md), [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md), and [owasp-asvs.md](../../.ai/security/owasp-asvs.md).

---

## 5. Performance Rules

- **Composite indexes for hot paths:** Index `(tenant_id, item_id, location_id)`, `(tenant_id, status, created_at)`, and `(tenant_id, source_doc_type, source_doc_id)` per [indexing.md](../../.ai/database/indexing.md).
- **CQRS read projections:** Serve stock valuation, aging, turnover, and BOM explosion reports from materialized views or read replicas with cycle-detection guards on recursive BOM trees per [query-optimization.md](../../.ai/database/query-optimization.md).
- **Cursor pagination & dense grid virtualization:** Paginate ledger histories and order lines with cursor pagination; virtualize large line-item grids and pick-lists in the UI per [crm-erp-dashboard-ux.md](../../.ai/ui-ux/crm-erp-dashboard-ux.md) and [data-tables-grids.md](../../.ai/ui-ux/data-tables-grids.md).
- **Async document & batch workloads:** Offload PO/GRN PDF rendering, barcode label batches, FIFO recalculation, and cycle-count reconciliation to idempotent background workers.
- **Connection hygiene:** Use transaction-scoped pooling with explicit `statement_timeout` and `lock_timeout` bounds so a stuck warehouse batch cannot exhaust the pool per [connection-pooling.md](../../.ai/database/connection-pooling.md).

---

## 6. Testing Rules

- **Concurrency & race tests:** Stress-test parallel reservations and shipments against the final available unit; assert zero negative stock and zero double allocation.
- **Deadlock resistance tests:** Run concurrent multi-SKU orders referencing overlapping items in reversed line order; assert deterministic lock acquisition produces zero persistent deadlocks.
- **Ledger reconciliation tests:** Property-test random sequences of receipts, transfers, partial shipments, returns, and adjustments; assert materialized balances equal summed ledger movements.
- **SoD & fiscal lock tests:** Verify creator self-approval returns `403`, backdated postings into closed periods fail atomically, and 3-way match variances block auto-approval.
- **Idempotency & duplicate replay tests:** Replay identical GRN, shipment, and adjustment requests; assert single ledger posting and unchanged balances.
- **Traceability tests:** Verify FEFO lot picking order and full forward/backward recall lookup (`lot/serial -> vendor GRN -> shipped customers`).
- **General pyramid:** Inherit coverage gates from [testing-standards.md](../../.ai/standards/testing-standards.md).

---

## 7. Code Review Checklist

- [ ] No direct mutation or deletion of `stock_ledger_entries` or posted PO/GRN/shipment/journal rows.
- [ ] All quantity and unit-cost calculations use fixed decimals or `BIGINT` minor units (zero floating-point math).
- [ ] Multi-SKU balance updates acquire row locks in deterministic sorted order inside a single transaction.
- [ ] Mixed-UoM inputs are normalized to SKU base UoM before arithmetic or validation.
- [ ] `Idempotency-Key` and unique source-line constraints protect every posting endpoint.
- [ ] Segregation of Duties checks run server-side for approvals, vendor creation, and payout release.
- [ ] Fiscal period open/closed status is validated atomically against the document's accounting date.
- [ ] Three-way match tolerance exceptions route to explicit review rather than silent approval.
- [ ] Queries, caches, and attachments enforce `tenant_id` and branch/warehouse authorization scope.
- [ ] Dense ERP UI screens handle loading, empty, error, and success states with keyboard/barcode ergonomics per [ux-states.md](../../.ai/ui-ux/ux-states.md).

---

## 8. Common Mistakes

| Mistake | Operational / Financial Impact | Required Remediation |
|---|---|---|
| Updating `quantity_on_hand` without a ledger row | Unexplainable shrinkage and failed audits | Append immutable `stock_ledger_entries` in the same tx |
| Checking stock in app memory before decrementing | Overselling under concurrent checkouts | Use atomic conditional update or sorted `FOR UPDATE` locks |
| Locking SKUs in request line order | Peak-hour AB/BA transaction deadlocks | Sort `(item_id, location_id, lot_id)` before locking |
| Using floats for quantities or unit costs | Costing drift and inventory valuation errors | Use `NUMERIC(18, 6)` / `NUMERIC(20, 6)` / `BIGINT` minor units |
| Allowing PO creators to approve own orders | Insider procurement fraud / SOX failure | Enforce server-side SoD policy checking actor !== creator |
| Using DB auto-increment for legal voucher numbers | Numbering gaps after rolled-back transactions | Allocate via row-locked counter table inside committing tx |
| Hard-deleting canceled/mistaken GRNs | Broken audit chain and unlinked AP accruals | Post linked reversing/return documents |
| Unbounded recursive BOM queries | CPU spikes or infinite loops on cyclic BOMs | Enforce max depth and cycle-detection guards |

---

## 9. AI Instructions

- **Read first:** Load [erp.md](../../.ai/domains/erp.md), [folder-structures/erp.md](../../.ai/standards/folder-structures/erp.md), and [crm-erp-compliance.md](../../checklists/crm-erp-compliance.md) before designing or modifying any ERP module.
- **State invariants explicitly:** Before coding a movement, approval, or costing change, state the ledger impact, lock order, SoD rule, UoM conversion, fiscal-period check, and reversing-document strategy.
- **Never simplify away controls:** Do NOT replace append-only ledger rows with direct balance updates, remove `FOR UPDATE` locks, introduce floats, or skip `Idempotency-Key` checks even for MVP tasks.
- **Ask when policy is ambiguous:** Do not invent costing method defaults (FIFO vs. WAC), backorder allowance, or 3-way match variance tolerances — confirm business rules explicitly.
- **Verify empirically:** Include tests covering concurrency, idempotency, SoD, and ledger reconciliation in every PR touching inventory, procurement, or fulfillment.

---

## 10. Production Checklist

- [ ] Runtime DB role verified to lack `UPDATE`/`DELETE` on immutable stock and audit ledger tables.
- [ ] Daily automated reconciliation job comparing `SUM(stock_ledger_entries)` vs. `inventory_balances` active and alerting on any non-zero delta.
- [ ] Cycle-count variance workflow and supervisor approval thresholds configured per tenant.
- [ ] Fiscal period calendar initialized with automated lock-date guardrails and close runbook.
- [ ] Gapless sequence counters seeded and load-tested for concurrent PO/GRN/shipment issuance.
- [ ] Three-way match tolerances and Segregation of Duties matrices reviewed with finance/compliance owner.
- [ ] Lot/serial recall traceability query tested end-to-end under production-scale row counts.
- [ ] Async PDF/label worker queues monitored for depth, retries, and dead-letter alerts.
- [ ] Backup/restore and PITR drills verified per [backup.md](../../.ai/database/backup.md) and [disaster-recovery.md](../../checklists/disaster-recovery.md).
- [ ] Completed [crm-erp-compliance.md](../../checklists/crm-erp-compliance.md), [owasp-asvs.md](../../checklists/owasp-asvs.md), and [production-launch.md](../../checklists/production-launch.md).
