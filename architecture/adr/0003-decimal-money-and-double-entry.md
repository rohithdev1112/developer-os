# ADR-0003: Integer Minor-Unit / Fixed-Precision Money & Double-Entry Ledger

- **Status:** Accepted
- **Date:** 2026-04-01
- **Decision Makers:** Developer OS Architecture & Billing Domain Owners
- **Domain / Scope:** Billing, Invoicing, ERP Accounting, Payments, Subscriptions, Tax
- **Related Links:** [Billing & Double-Entry Ledger Architecture](../billing-ledger-architecture.md), [Double-Entry Database Guide](../../.ai/database/double-entry-ledger.md), [Billing/PCI/Tax Checklist](../../checklists/billing-pci-tax.md)

---

## 1. Context & Problem Statement

IEEE-754 floating-point arithmetic (`0.1 + 0.2 !== 0.3`) produces silent rounding drift, broken invoice totals, unreconcilable payouts, and tax discrepancies across currencies with different decimal scales (e.g., JPY `0`, USD/EUR/INR `2`, KWD/BHD `3`). Likewise, mutable balance columns (`UPDATE accounts SET balance = balance - 100`) erase audit trails, fail under concurrent updates, and prevent reliable financial reconciliation or statutory tax audits.

## 2. Decision Drivers

- Exact, deterministic arithmetic across all currencies and fractional unit prices/tax rates.
- Complete, tamper-evident audit trail compatible with GAAP/IFRS accounting and tax authorities.
- Safe idempotent retries for payments, refunds, webhooks, and payouts.
- Database-enforced balance invariants that cannot be bypassed by application bugs.

## 3. Considered Options

1. **Option A — Floating-point columns + mutable `balance` fields:** Fast to prototype; unacceptable correctness, rounding, and audit defects.
2. **Option B — Decimal columns + mutable balance updated in place with audit log table:** Fixes rounding drift, still risks divergence between balance and audit log during bugs or partial writes.
3. **Option C — Integer minor units (`BIGINT`) or fixed-precision `NUMERIC` + immutable append-only double-entry ledger:** Exact math, self-balancing, fully reconstructible, auditable by design.

## 4. Decision Outcome

Chosen option: **Option C — Exact integer minor units / fixed-precision `NUMERIC` paired with an immutable double-entry ledger**.

Mandatory rules for all billing, ERP, payroll, wallet, and payment code:
1. **No floats anywhere:** Money values in APIs/DBs use integer minor units (`amount_minor: BIGINT` + ISO-4217 `currency: CHAR(3)`) **or** fixed-precision `NUMERIC(20, 4)` / `NUMERIC(20, 6)` for unit prices, tax rates, and FX rates. In application memory use `BigInt`, `decimal.js`, or PHP `brick/math` (`BigDecimal`)—never native `float`/`number` arithmetic.
2. **Double-entry journal:** Every posted financial event writes a balanced `journal_entry` whose `journal_lines` satisfy `SUM(debits) = SUM(credits)` per currency, verified by a deferred DB constraint trigger at `COMMIT`.
3. **Append-only immutability:** Runtime DB roles have no `UPDATE` or `DELETE` privileges on posted `journal_entries`, `journal_lines`, or posted invoices. Corrections are posted exclusively via linked reversing entries / credit notes (`reverses_id`).
4. **Explicit rounding & allocation:** Document rounding mode and distribute split remainders (discounts, multi-line tax) using the largest-remainder method so line items sum exactly to header totals.
5. **Idempotency & reconciliation:** Mutating payment/posting endpoints require unique `idempotency_key`s scoped by `tenant_id`. Run daily three-way reconciliation against PSP settlements and bank payouts.

## 5. Consequences

### Positive
- Zero penny/paise/cent drift across invoices, taxes, discounts, FX conversions, and payouts.
- Complete point-in-time balance reconstruction and effortless external audit verification.
- Safe handling of partial refunds, chargebacks, retainers, deferred revenue, and multi-currency clearing.

### Negative / Trade-Offs
- Slightly more schema and domain modeling upfront compared to single mutable balance columns.
- High-volume balance reads require maintaining transactional snapshot projections or materialized roll-ups keyed by `(tenant_id, account_id, currency)` reconciled against journal lines.

## 6. Verification & Enforcement

- Unit tests assert exact rounding/remainder allocation across multi-currency cases (0, 2, and 3 decimal currencies).
- Database integration tests verify deferred trigger rejects unbalanced entries and runtime DB role cannot `UPDATE`/`DELETE` posted lines.
- Static review/lint rejects float arithmetic in `billing/` and `ledger/` modules.
- Pre-launch gate: [checklists/billing-pci-tax.md](../../checklists/billing-pci-tax.md).
