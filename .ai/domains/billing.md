# Billing, Invoicing & Double-Entry Ledger Specification

> **Scope:** Financial-grade SaaS subscriptions, metered usage, tax/e-invoicing, invoices, credit notes, payment allocation, dunning, and **immutable double-entry general ledger**.  
> **Companion Specs:** [payments.md](../backend/payments.md) · [idempotency.md](../backend/idempotency.md) · [webhooks.md](../backend/webhooks.md)

---

## 1. Non-Negotiable Accounting & Financial Laws

1. **Zero IEEE-754 floats anywhere.** Store currency amounts as `BIGINT` minor units (with ISO-4217 exponent map — JPY=0, USD/EUR/INR=2, KWD=3) and unit rates/FX/tax rates as `NUMERIC(20, 6)`. All TS math uses `bigint`.
2. **Double-entry balance invariant: `SUM(debits) === SUM(credits)` per currency inside every journal entry.** Enforce both in the pure domain layer **and** via a deferred PostgreSQL constraint trigger (`CONSTRAINT TRIGGER ... DEFERRABLE INITIALLY DEFERRED`) so an unbalanced journal entry can **literally never commit**.
3. **Strict immutability of posted records.** Issued invoices, credit notes, payment allocations, and posted journal entries are **never updated or deleted** (revoke `UPDATE`/`DELETE` grants from app runtime role!). Errors are corrected exclusively via reversing/adjusting journal entries or linked Credit Notes.
4. **Gapless sequential numbering (legal requirement in EU/India/VAT/GST regimes).** Allocate invoice numbers inside the issuing transaction using an atomic counter table (`invoice_sequences`), never PostgreSQL `SEQUENCE` (which creates gaps on rollback).
5. **Exact rounding & allocation.** Use largest-remainder `bigint` allocation across lines/discounts/installments so subtotals + taxes always reconcile to the exact cent.

---

## 2. Double-Entry General Ledger Schema (PostgreSQL)

```sql
CREATE TABLE ledger_accounts (
  tenant_id      UUID        NOT NULL,
  id             UUID        NOT NULL,
  code           TEXT        NOT NULL,  -- e.g. '1000' Cash, '1200' AR, '2100' Tax Payable, '4000' Revenue
  name           TEXT        NOT NULL,
  account_type   TEXT        NOT NULL CHECK (account_type IN ('asset', 'liability', 'equity', 'revenue', 'expense')),
  normal_balance TEXT        NOT NULL CHECK (normal_balance IN ('debit', 'credit')),
  currency       CHAR(3)     NOT NULL,
  is_system      BOOLEAN     NOT NULL DEFAULT false,
  is_active      BOOLEAN     NOT NULL DEFAULT true,
  PRIMARY KEY (tenant_id, id),
  UNIQUE (tenant_id, code)
);

CREATE TABLE journal_entries (
  tenant_id        UUID        NOT NULL,
  id               UUID        NOT NULL,
  entry_number     TEXT        NOT NULL,
  entry_date       DATE        NOT NULL,       -- accounting date (checked against open fiscal period)
  description      TEXT        NOT NULL,
  source_type      TEXT        NOT NULL,       -- 'invoice', 'credit_note', 'payment', 'refund', 'manual'
  source_id        UUID        NOT NULL,
  idempotency_key  TEXT        NOT NULL,
  reversal_of_id   UUID,
  posted_by        UUID        NOT NULL,
  posted_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (tenant_id, id),
  UNIQUE (tenant_id, entry_number),
  UNIQUE (tenant_id, idempotency_key)
);

CREATE TABLE journal_lines (
  tenant_id     UUID        NOT NULL,
  id            UUID        NOT NULL,
  entry_id      UUID        NOT NULL,
  account_id    UUID        NOT NULL,
  direction     TEXT        NOT NULL CHECK (direction IN ('debit', 'credit')),
  amount_minor  BIGINT      NOT NULL CHECK (amount_minor > 0),
  currency      CHAR(3)     NOT NULL,
  fx_rate_base  NUMERIC(20, 6) NOT NULL DEFAULT 1.000000,
  memo          TEXT,
  PRIMARY KEY (tenant_id, id),
  FOREIGN KEY (tenant_id, entry_id) REFERENCES journal_entries (tenant_id, id),
  FOREIGN KEY (tenant_id, account_id) REFERENCES ledger_accounts (tenant_id, id)
);

-- Deferred trigger mathematically forbids committing an unbalanced journal entry!
CREATE OR REPLACE FUNCTION enforce_balanced_journal_entry() RETURNS trigger AS $$
DECLARE
  v_unbalanced_count INT;
BEGIN
  SELECT COUNT(*) INTO v_unbalanced_count
  FROM (
    SELECT currency,
           SUM(CASE WHEN direction = 'debit' THEN amount_minor ELSE -amount_minor END) AS net
    FROM journal_lines
    WHERE tenant_id = NEW.tenant_id AND entry_id = NEW.entry_id
    GROUP BY currency
    HAVING SUM(CASE WHEN direction = 'debit' THEN amount_minor ELSE -amount_minor END) <> 0
        OR COUNT(*) < 2
  ) u;
  IF v_unbalanced_count > 0 THEN
    RAISE EXCEPTION 'Journal entry % is unbalanced or has fewer than 2 lines', NEW.entry_id
      USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER trg_journal_lines_balanced
AFTER INSERT ON journal_lines
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION enforce_balanced_journal_entry();
```

### Standard Automated Posting Examples
- **Issue Invoice ($100 + $18 tax):** `DR Accounts Receivable $118` | `CR Revenue $100` | `CR Tax Payable $18`
- **Receive Payment ($118, $3 gateway fee):** `DR Cash/Bank $115` | `DR Payment Fees Expense $3` | `CR Accounts Receivable $118`
- **Deferred Annual Subscription ($1,200 paid upfront):** `DR Cash $1,200` | `CR Deferred Revenue $1,200`; monthly recognition job posts `DR Deferred Revenue $100` | `CR Subscription Revenue $100`.
- **Issue Credit Note ($50 + $9 tax):** `DR Revenue Contra/Returns $50` | `DR Tax Payable $9` | `CR Accounts Receivable $59`

---

## 3. Invoice State Machine & Subscription Lifecycle

```mermaid
stateDiagram-v2
  [*] --> Draft
  Draft --> Issued : issue(assign_gapless_no, lock_totals, post_gl)
  Draft --> Deleted : delete_draft_only
  Issued --> PartiallyPaid : allocate_payment(partial)
  Issued --> Paid : allocate_payment(full)
  Issued --> Overdue : past_due_date
  Overdue --> PartiallyPaid : allocate_payment(partial)
  Overdue --> Paid : allocate_payment(full)
  Overdue --> Uncollectible : write_off_bad_debt(post_gl)
  Issued --> Void : void_with_credit_note
  PartiallyPaid --> Paid : allocate_remaining
  Paid --> [*]
```

### Snapshotting Rule (Crucial!)
When an invoice moves `Draft → Issued`, **snapshot immutable copies** of seller legal name/address/tax ID, buyer billing address/tax ID, line descriptions, unit prices, tax rates, and tax regime notes directly onto the invoice row. Editing a customer's address or plan price 6 months later must **never** alter historical issued invoice PDFs!

### SaaS Subscription, Proration & Dunning
- **States:** `trialing → active → past_due → unpaid → canceled | paused`.
- **Mid-cycle upgrade/downgrade:** Compute exact second/day-based proration credit & charge with largest-remainder rounding; always preview exact prorated total (`POST /subscriptions/{id}/preview-change`) before confirming.
- **Metered usage:** Ingest usage events idempotently (`idempotency_key` = event ID), aggregate per `(tenant_id, subscription_id, metric_key, billing_period)`, never double-bill replayed events.
- **Dunning flow:** Smart retry schedule (e.g., Day 1, 3, 5, 7) + escalating emails + grace period banner before soft-locking writes (never abruptly delete customer data on a single declined card!).

---

## 4. Tax, E-Invoicing & Compliance

- Support jurisdiction-aware tax calculation (VAT/GST intra-state CGST+SGST vs inter-state IGST, EU reverse charge, US sales tax nexus via Stripe Tax/Avalara/TaxJar adapter).
- Store tax breakdown **per line item** with `tax_code`, `tax_rate_bps`, `taxable_minor`, `tax_minor`, and exemption reason.
- Retention: Store immutable issued invoice PDFs + XML (UBL/Peppol/e-Invoice JSON where mandated) + audit trail for statutory retention (typically 7–10 years) in WORM-capable storage.
- Closed fiscal period guard: Reject journal entries dated `<= closed_through_date`.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Unbalanced ledger committed due to bug | Deferred PG constraint trigger enforces `SUM(dr) === SUM(cr)` at commit. |
| Duplicate invoice issued on double-click | `Idempotency-Key` + `FOR UPDATE` + status guard + gapless counter in same tx. |
| Historical invoice changes after customer edits address | Snapshot seller/buyer/price/tax fields verbatim at issuance time. |
| Payment over-allocates invoice balance | `SELECT ... FOR UPDATE` on invoice + check `allocated <= balance_due_minor`. |
| Rounding penny discrepancy in revenue reports | `BIGINT` minor units + largest-remainder allocation + daily trial-balance invariant check. |
| Float leakage in frontend/backend API | Serialize monetary amounts as exact integer minor-unit strings. |
