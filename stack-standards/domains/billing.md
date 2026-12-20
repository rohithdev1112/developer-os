# Billing Domain Stack Standard

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [README.md](../../.ai/standards/README.md).  
> **Canonical Domain Specs:** [billing.md](../../.ai/domains/billing.md) · [folder-structures/billing.md](../../.ai/standards/folder-structures/billing.md) · [double-entry-ledger.md](../../.ai/database/double-entry-ledger.md) · [billing-pci-tax.md](../../checklists/billing-pci-tax.md)  
> **Scope:** Financial-grade billing, subscriptions, metered usage, tax/e-invoicing, credit notes, payment allocation, dunning, PCI scope minimization, and immutable double-entry general ledger.

---

## 1. Folder Structure

```text
billing-platform/src/
├── bootstrap/                  # Composition root, gateway/webhook wiring, scheduled jobs
├── config/                     # Schema-validated env, currency/tax, and retry policy config
├── shared/
│   ├── kernel/                 # TenantId, Money (bigint minor units), Currency, IdempotencyKey
│   ├── idempotency/            # Request-hash idempotency store scoped by tenant + key
│   ├── numbering/              # Gapless legal invoice/credit-note counter allocator
│   └── outbox/                 # Transactional outbox relay and idempotent consumer store
└── modules/
    ├── catalog/                # Products, versioned immutable prices, tiers, coupons
    ├── subscriptions/          # Trial/active/past_due/paused/canceled state machine & proration
    ├── metering/               # Idempotent usage ingestion and billing-period rollups
    ├── invoicing/              # Draft -> issued (immutable snapshot) -> paid/overdue/void, credit notes
    ├── tax/                    # Jurisdiction tax port (VAT/GST/reverse charge/sales tax ACL)
    ├── payments/               # PaymentIntents, refunds, disputes, tokenized methods ONLY
    │   └── infrastructure/
    │       ├── gateways/       # Provider adapters implementing PaymentGatewayPort
    │       └── webhooks/       # Raw-body HMAC verifier + deduplicating event inbox
    ├── ledger/                 # Immutable double-entry chart of accounts, journals, lines
    ├── dunning/                # Smart retry schedules, grace periods, escalation notifications
    ├── entitlements/           # Authoritative plan feature/quota snapshot (Primary DB read)
    └── reconciliation/         # Daily gateway payout vs. internal ledger variance detector
```

- Maintain strict vertical-slice encapsulation per [folder-structure.md](../../.ai/standards/folder-structure.md).
- Isolate every third-party payment or tax provider behind an anti-corruption port; domain modules `MUST NOT` import provider SDK types directly.

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Monetary values | Explicit `_minor` integer units + ISO-4217 currency | `subtotal_minor`, `tax_minor`, `balance_due_minor`, `currency` |
| Rates & FX factors | Explicit `_bps` or fixed-decimal suffix | `tax_rate_bps`, `fx_rate_base`, `unit_rate_numeric` |
| Ledger entities | Strict accounting nouns | `LedgerAccount`, `JournalEntry`, `JournalLine`, `CreditNote` |
| Document numbers | Jurisdiction-compliant gapless prefix + FY + seq | `INV-2026-000041`, `CN-2026-000007` |
| Webhook inbox keys | Provider + provider event identifier | `provider`, `provider_event_id` (unique composite) |
| Domain events | `billing.entity.past-tense.vN` | `billing.invoice.issued.v1`, `billing.payment.settled.v1` |
| REST API routes | Versioned plural nouns + explicit lifecycle actions | `/api/v1/invoices/{id}/issue`, `/api/v1/subscriptions/{id}/preview-change` |

- Defer shared casing rules to [naming.md](../../.ai/standards/naming.md) and [database/naming.md](../../.ai/database/naming.md).

---

## 3. Architecture

- **Zero IEEE-754 floating-point math:** Represent all monetary amounts as integer minor units (`BIGINT` in SQL, `bigint` in TypeScript) using an ISO-4217 exponent map, and unit/FX/tax rates as fixed decimals (`NUMERIC(20, 6)`). Use largest-remainder allocation so subtotals, discounts, and taxes always reconcile to the exact cent.
- **Double-entry balance invariant:** Enforce `SUM(debits) === SUM(credits)` per currency and minimum 2 lines per journal entry both in the pure domain layer AND via a deferred database constraint trigger so unbalanced entries can never commit.
- **Immutable posted records:** Issued invoices, credit notes, payment allocations, and posted journal entries `MUST NOT` be updated or deleted. Corrections `MUST` flow through reversing journal entries or linked credit notes.
- **Gapless sequential numbering:** Allocate legal invoice and credit-note numbers inside the issuing transaction via a row-locked sequence table (`invoice_sequences`), never auto-increment sequences that create gaps on rollback.
- **Issuance-time snapshotting:** Moving an invoice from `Draft` to `Issued` `MUST` copy immutable seller/buyer legal details, tax IDs, addresses, line descriptions, unit prices, and tax regimes onto the invoice record so future profile edits never rewrite history.
- **Versioned prices & server-side authority:** Never mutate an active `Price` referenced by live subscriptions; create a new price version. Checkout endpoints `MUST` accept identifiers (`priceId`, `quantity`, `couponCode`) only and compute amounts, discounts, and taxes exclusively server-side.
- **Deferred revenue & proration:** Record upfront annual subscriptions to `Deferred Revenue` and recognize ratably; preview mid-cycle upgrade/downgrade prorations before confirming.
- **Reference docs:** [transactions.md](../../.ai/database/transactions.md), [double-entry-ledger.md](../../.ai/database/double-entry-ledger.md), and [api-standards.md](../../.ai/standards/api-standards.md).

---

## 4. Security Rules

- **PCI DSS scope minimization:** Never receive, process, log, or store raw card PAN, CVV, or track data on backend servers or databases. Use client-side tokenized elements and persist only opaque gateway tokens, brand, last 4 digits, and expiry per [payment-pci.md](../../.ai/security/payment-pci.md).
- **Webhook authenticity & replay defense:** Verify raw-body HMAC signatures with constant-time comparison and enforce a strict replay timestamp window (`<= 5 min`). Deduplicate `(provider, provider_event_id)` in a unique DB inbox table inside the transaction, acknowledge duplicates with `200 OK`, and handle out-of-order delivery via provider timestamps/versions per [webhook-security.md](../../.ai/security/webhook-security.md).
- **Mandatory idempotency:** Require `Idempotency-Key` on every charge, refund, invoice issuance, credit note, and subscription mutation; pass deterministic derived keys to upstream gateways.
- **Least-privilege DB grants:** Revoke `UPDATE` and `DELETE` permissions from the application runtime role on `journal_entries`, `journal_lines`, and finalized immutable document tables per [database/security.md](../../.ai/database/security.md).
- **Closed fiscal period guard:** Reject journal postings dated on or before the closed period boundary.
- **Tenant & billing-admin authorization:** Restrict invoice, payment method, tax ID, and refund endpoints strictly to authorized tenant `billing_admin`/`owner` roles; enforce server-side checks on every read/write per [authorization-rbac-abac.md](../../.ai/security/authorization-rbac-abac.md) and [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md).
- **PII & financial log redaction:** Never emit raw payment payloads, billing addresses, tax IDs, or API keys in logs per [logging.md](../../.ai/security/logging.md).
- **Statutory WORM retention:** Retain issued invoice PDFs, structured e-invoice payloads (UBL/Peppol/GST JSON), and audit trails in immutable storage for the applicable statutory period (typically 7–10 years).

---

## 5. Performance Rules

- **Hot-path composite indexes:** Index `(tenant_id, status, due_date)`, `(tenant_id, subscription_id, period_start)`, and `(provider, provider_event_id)` per [indexing.md](../../.ai/database/indexing.md).
- **Authoritative reads vs. analytical reads:** Read entitlement checks and balance-due allocations from the Primary database to avoid stale-replica over-allocation or entitlement leaks; route revenue dashboards, MRR/ARR cohorts, and aging reports to read replicas or materialized projections.
- **Metered ingestion batching:** Deduplicate high-volume usage events idempotently via unique event keys, buffer raw ingestion safely, and aggregate into period rollup rows before billing runs per [query-optimization.md](../../.ai/database/query-optimization.md).
- **Async PDF & webhook execution:** Return `200 OK` quickly after committing verified webhooks into the inbox table; perform invoice PDF rendering, tax-provider filing, email delivery, and dunning retries in background workers.
- **Serialization precision:** Serialize monetary integer minor units as strings in JSON APIs to prevent client-side JavaScript precision loss on large `bigint` values.

---

## 6. Testing Rules

- **Property-based math tests:** Verify largest-remainder rounding, tax splits, multi-line discounts, and proration never lose or fabricate a single minor unit across randomized inputs.
- **Ledger balance tests:** Assert balanced `DR`/`CR` postings across issuance, partial/full payment, gateway fee deduction, deferred recognition, refunds, credit notes, chargebacks, and write-offs; verify unbalanced inserts fail at commit.
- **Webhook adversarial tests:** Test invalid signature (`400`/`401`), expired timestamp, duplicate replay (`200` no-op), and out-of-order event sequences.
- **Concurrency & over-allocation tests:** Fire parallel payments against the same invoice; assert row locking blocks over-allocation (`allocated <= balance_due_minor`).
- **Snapshot immutability tests:** Edit customer address/tax ID and plan price after invoice issuance; assert issued invoice data and PDF remain byte-consistent.
- **Dunning & grace-period tests:** Verify smart retry cadence, escalating notices, read-only soft lock, and seamless recovery upon successful payment.
- **General standard:** Inherit coverage gates from [testing-standards.md](../../.ai/standards/testing-standards.md).

---

## 7. Code Review Checklist

- [ ] Zero floating-point operators or DB `FLOAT`/`DOUBLE` columns touch currency, tax, discount, or FX math.
- [ ] Every financial mutation writes balanced double-entry journal lines referencing an open fiscal period.
- [ ] Posted invoices, credit notes, allocations, and ledger rows have no `UPDATE`/`DELETE` paths.
- [ ] Invoice issuance snapshots seller/buyer/price/tax details and allocates gapless numbers inside one tx.
- [ ] Checkout and subscription routes derive prices, coupons, and taxes strictly server-side.
- [ ] `Idempotency-Key` is required and propagated deterministically to external payment gateways.
- [ ] Webhooks verify raw-body HMAC signature + timestamp window and deduplicate via unique DB inbox.
- [ ] Zero raw PAN/CVV/cardholder secrets appear in schemas, DTOs, tests, or logs.
- [ ] Monetary API payloads serialize minor units safely (exact integer strings).
- [ ] Invoice/payment UX follows [billing-invoice-ux.md](../../.ai/ui-ux/billing-invoice-ux.md) with explicit rounding, tax, and proration previews.

---

## 8. Common Mistakes

| Mistake | Financial / Compliance Risk | Required Remediation |
|---|---|---|
| Using IEEE-754 floats for currency or tax | Penny discrepancies and failed trial balances | Use `BIGINT` minor units + fixed decimals + largest remainder |
| Directly updating balance columns without journals | Unauditable books and silent drift | Post immutable balanced double-entry `journal_lines` |
| Trusting client-supplied price/amount/discount | Trivial checkout tampering / revenue loss | Accept `priceId` + `quantity` only; compute server-side |
| Processing webhooks without dedup or order guards | Double credits, reversed status regressions | Unique inbox table + timestamp/version transition checks |
| Mutating active `Price` rows or customer snapshots | Corrupted historical invoices and legal non-compliance | Version prices; snapshot invoice fields at issuance |
| Using DB sequences for statutory invoice numbers | Illegal gaps after rolled-back transactions | Allocate via row-locked counter table in committing tx |
| Storing raw PAN/CVV or logging webhook payloads | Severe PCI-DSS scope expansion and breach liability | Tokenize client-side; redact sensitive fields before logging |
| Hard-locking/deleting data on first failed card | Preventable churn and angry enterprise customers | Apply dunning retry schedule + read-only grace period |

---

## 9. AI Instructions

- **Read first:** Load [billing.md](../../.ai/domains/billing.md), [folder-structures/billing.md](../../.ai/standards/folder-structures/billing.md), [double-entry-ledger.md](../../.ai/database/double-entry-ledger.md), and [billing-pci-tax.md](../../checklists/billing-pci-tax.md) before any financial edit.
- **Zero shortcuts on money:** Never use floats, skip double-entry posting, bypass idempotency, omit signature verification, or weaken immutability grants even in prototypes.
- **Confirm jurisdiction rules:** Do NOT invent VAT/GST/sales-tax nexus rates, statutory retention durations, rounding conventions, or refund policies — ask when unspecified.
- **Design for reconciliation:** Every new billing flow `MUST` specify its balanced `DR`/`CR` legs, idempotency key derivation, failure reversal path, and reconciliation impact.
- **Verify empirically:** Always run property-based rounding, ledger balance, webhook replay, and concurrency tests before completing the task.

---

## 10. Production Checklist

- [ ] Deferred DB balance trigger verified active and runtime role revoked `UPDATE`/`DELETE` on ledger tables.
- [ ] Daily automated reconciliation job comparing gateway settlements vs. internal ledger live and paging on non-zero variance.
- [ ] Trial balance invariant monitor running daily across all tenants and currencies.
- [ ] Gapless invoice/credit-note sequences audited and concurrency-tested per jurisdiction.
- [ ] Webhook signature secrets configured with rotation procedure and replay-window enforcement verified.
- [ ] PCI scope verified minimal (no PAN/CVV anywhere in logs, DB, APM, or error trackers).
- [ ] Tax adapter / e-invoice archival (WORM storage, 7–10 yr retention) tested for required operating jurisdictions.
- [ ] Dunning retry schedule, grace-period read-only UX, and failed-payment notifications tested end-to-end.
- [ ] Completed [billing-pci-tax.md](../../checklists/billing-pci-tax.md), [database-migration.md](../../checklists/database-migration.md), [owasp-asvs.md](../../checklists/owasp-asvs.md), and [production-launch.md](../../checklists/production-launch.md).
