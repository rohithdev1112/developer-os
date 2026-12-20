# Billing & Double-Entry Ledger Architecture

Production architecture for invoicing, subscriptions, payment orchestration, refunds, taxes, and **immutable double-entry accounting**. Built for zero rounding drift, zero duplicate charges, and full auditability.

> See also [ADR 0003 — Decimal / Minor-Unit Money & Double-Entry Ledger](./adr/0003-decimal-money-and-double-entry.md).

---

## 1. System Flow

```mermaid
flowchart LR
    sub["Subscription / Order Engine"] --> inv["Invoice Service (Draft -> Finalized)"]
    inv --> tax["Tax Engine (Jurisdiction Snapshot)"]
    inv --> ledger["Double-Entry Ledger (Append-Only)"]
    inv --> pay["Payment Orchestrator (Idempotency Key)"]
    pay --> psp["PSP (Stripe / Razorpay / Adyen)"]
    psp -- "Signed Webhook (HMAC)" --> wh["Webhook Ingest (Verify + Dedup)"]
    wh --> pay
    pay --> ledger
    recon["Daily Reconciliation Job"] --> psp
    recon --> ledger
```

---

## 2. Double-Entry Core Schema (PostgreSQL)

Every monetary state change produces a **balanced journal entry** where `SUM(debits) = SUM(credits)` per `(journal_entry_id, currency)`.

```sql
CREATE TABLE billing.accounts (
    id              UUID PRIMARY KEY,
    tenant_id       UUID NOT NULL,
    code            TEXT NOT NULL,                -- e.g. '1100-AR', '4000-REVENUE', '2100-TAX-PAYABLE'
    account_type    TEXT NOT NULL CHECK (account_type IN ('ASSET','LIABILITY','EQUITY','REVENUE','EXPENSE')),
    currency        CHAR(3) NOT NULL,             -- ISO 4217
    normal_balance  TEXT NOT NULL CHECK (normal_balance IN ('DEBIT','CREDIT')),
    UNIQUE (tenant_id, code, currency)
);

CREATE TABLE billing.journal_entries (
    id               UUID PRIMARY KEY,
    tenant_id        UUID NOT NULL,
    idempotency_key  TEXT NOT NULL,
    source_type      TEXT NOT NULL,               -- 'invoice', 'payment', 'refund', 'credit_note', 'payout'
    source_id        UUID NOT NULL,
    description      TEXT NOT NULL,
    posted_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    reverses_id      UUID REFERENCES billing.journal_entries(id),
    UNIQUE (tenant_id, idempotency_key)
);

CREATE TABLE billing.journal_lines (
    id               UUID PRIMARY KEY,
    tenant_id        UUID NOT NULL,
    journal_entry_id UUID NOT NULL REFERENCES billing.journal_entries(id),
    account_id       UUID NOT NULL REFERENCES billing.accounts(id),
    direction        TEXT NOT NULL CHECK (direction IN ('DEBIT','CREDIT')),
    amount_minor     BIGINT NOT NULL CHECK (amount_minor > 0),  -- ALWAYS positive minor units
    currency         CHAR(3) NOT NULL
);
```

### Database-Level Balance & Immutability Enforcement
- Add a **deferred constraint trigger** on `journal_lines` verifying at `COMMIT` that for every touched `journal_entry_id`:
  - At least 2 lines exist.
  - Per `currency`, `SUM(amount_minor WHERE direction='DEBIT') = SUM(amount_minor WHERE direction='CREDIT')`.
- **Revoke `UPDATE` and `DELETE`** on `journal_entries` and `journal_lines` from the application DB role. Corrections **always** post a new reversing entry referencing `reverses_id`.

---

## 3. Canonical Posting Examples (Invoice = $100.00 + $18.00 Tax)

| Event | Account | Direction | Amount (Minor Units) |
|---|---|---|---|
| **Invoice Finalized** | `1100 Accounts Receivable` | DEBIT | `11800` |
| | `4000 Subscription Revenue` | CREDIT | `10000` |
| | `2100 Tax Payable (GST/VAT)` | CREDIT | `1800` |
| **Customer Payment Settled** | `1010 PSP Clearing Account` | DEBIT | `11800` |
| | `1100 Accounts Receivable` | CREDIT | `11800` |
| **PSP Payout (Fee = $3.42)** | `1000 Bank Cash` | DEBIT | `11458` |
| | `5100 Payment Processing Fees` | DEBIT | `342` |
| | `1010 PSP Clearing Account` | CREDIT | `11800` |
| **Partial Refund ($20.00 net + $3.60 tax)** | `4090 Sales Returns / Refunds` | DEBIT | `2000` |
| | `2100 Tax Payable` | DEBIT | `360` |
| | `1010 PSP Clearing Account` | CREDIT | `2360` |

---

## 4. Money Arithmetic & Tax Rules

1. **Zero IEEE-754 floats:** Never store or compute currency with JS `number` floats or PHP `float`. Use `BIGINT` minor units (with explicit currency exponent table—JPY=0, USD/INR/EUR=2, KWD/BHD=3) or `NUMERIC(20, 4)` / `BigInt` / `brick/math` (`BigDecimal`).
2. **Deterministic rounding:** Document rounding mode (typically banker's rounding / half-even or jurisdiction-mandated half-up) and **allocate remainder cents** on line-item splits/discounts using the largest-remainder method so `SUM(lines) === invoice_total` to the exact minor unit.
3. **Immutable Tax Snapshots:** Persist tax jurisdiction, tax rate, tax code, seller/buyer tax IDs (GSTIN/VAT ID), exemption reason, and line-level tax breakdown on the finalized invoice. Never recompute historical invoices from current tax tables.
4. **Never Trust Client Prices or Totals:** Server resolves SKU prices, discounts, coupons, and taxes from authoritative DB records using the request's SKU IDs and quantities.

---

## 5. Idempotency, Webhooks & PCI Scope

- **Outbound Payment Calls:** Always pass a deterministic `Idempotency-Key` (e.g., `pay:{tenantId}:{invoiceId}:{attemptNo}`) to the PSP so timeouts/retries cannot double-charge a card.
- **Inbound Webhooks:**
  1. Read raw body buffer before JSON parsing; verify vendor HMAC signature with constant-time compare + timestamp tolerance (`<= 5 min`).
  2. Insert `(provider, provider_event_id)` into `webhook_events` with `UNIQUE` constraint inside transaction; duplicate deliveries return `200 OK` immediately.
  3. Never rely purely on client redirect URLs ("success page") to mark an invoice paid—only verified webhooks or server-side PSP capture queries settle balances.
- **PCI DSS Scope Minimization:** Use PSP hosted fields/Elements/Checkout so raw PAN and CVV **never** touch your servers, logs, or databases (targets SAQ A).

---

## 6. Three-Way Daily Reconciliation

Run an automated nightly reconciliation comparing:
1. **Internal Ledger** (`1010 PSP Clearing Account`)
2. **PSP Settlement / Balance Transactions Report**
3. **Bank Statement / Payout Feed**

Surface any variance > `0` minor units as a high-priority finance alert with exact transaction references—never auto-adjust discrepancies silently.

See [Billing Domain Rules](../.ai/domains/billing.md), [Double-Entry Database Guide](../.ai/database/double-entry-ledger.md), and [Billing/PCI/Tax Checklist](../checklists/billing-pci-tax.md).
