# Immutable Double-Entry Ledger Schema & Invariants

> **Scope:** Production-grade financial, billing, wallet, ERP, and accounting ledger design on PostgreSQL 16/17.  
> **Non-Negotiable Law:** Never store money as IEEE-754 floats. Never `UPDATE` or `DELETE` a posted ledger entry. Every journal transaction must balance to **exact zero** across its lines per currency.

---

## 1. Core Accounting Invariants

1. **Zero-sum per transaction per currency:** For every `journal_entry_id` and `currency_code`, `SUM(debits) - SUM(credits) = 0`.
2. **Signed representation OR explicit direction (`debit`/`credit`):** Use explicit `direction IN ('debit', 'credit')` with strictly positive `amount_minor > 0`, **or** signed `amount_minor <> 0` (`> 0` debit, `< 0` credit). Explicit `direction` + positive `amount_minor` eliminates sign-flip bugs and reads cleanly for auditors.
3. **Immutability:** Once a `journal_entry` is `'posted'`, neither it nor its `journal_lines` may ever be modified or deleted. Corrections happen **exclusively** via a new **reversing journal entry** referencing `reverses_entry_id`.
4. **Integer Minor Units (or Exact Fixed-Precision `NUMERIC`):**
   - Standard currencies (`USD`, `EUR`, `GBP`): `BIGINT` minor units (cents/pence).
   - Zero-decimal currencies (`JPY`, `KRW`): `BIGINT` (units).
   - Three-decimal currencies (`KWD`, `BHD`): `BIGINT` (fils).
   - Sub-cent pricing (metered API billing, unit FX rates): `NUMERIC(28, 10)` + explicit rounding rule (`HALF_EVEN` / banker's rounding) at invoice posting boundary.
5. **Idempotency:** Every external financial command (`POST /payments`, webhook, transfer) carries a unique `(tenant_id, idempotency_key)` enforced in the **same transaction** as the ledger post.
6. **Multi-currency isolation:** Never sum USD and EUR in the same balance check! FX conversions post explicit balancing legs through an **FX Clearing / Realized Gain-Loss** account per currency.

---

## 2. Production PostgreSQL 16/17 DDL

```sql
CREATE SCHEMA IF NOT EXISTS ledger;

-- 1. Chart of Accounts (per tenant, per currency)
CREATE TABLE ledger.accounts (
  id             UUID        NOT NULL,
  tenant_id      UUID        NOT NULL,
  code           TEXT        NOT NULL,          -- e.g. '1010-CASH-USD', '2010-USER-WALLET-USD'
  name           TEXT        NOT NULL,
  account_type   TEXT        NOT NULL,
  currency_code  CHAR(3)     NOT NULL,
  normal_balance TEXT        NOT NULL,          -- 'debit' (asset/expense) or 'credit' (liability/equity/revenue)
  allow_negative BOOLEAN     NOT NULL DEFAULT false,
  is_active      BOOLEAN     NOT NULL DEFAULT true,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT pk_ledger_accounts PRIMARY KEY (id),
  CONSTRAINT uq_ledger_accounts__tenant_id_id UNIQUE (tenant_id, id),
  CONSTRAINT uq_ledger_accounts__tenant_code UNIQUE (tenant_id, code),
  CONSTRAINT ck_ledger_accounts__type CHECK (account_type IN ('asset', 'liability', 'equity', 'revenue', 'expense')),
  CONSTRAINT ck_ledger_accounts__normal CHECK (normal_balance IN ('debit', 'credit')),
  CONSTRAINT ck_ledger_accounts__currency CHECK (currency_code ~ '^[A-Z]{3}$')
);

-- 2. Materialized Account Balance (updated atomically in same txn as posting!)
-- Separate narrow hot table prevents MVCC bloat on accounts metadata.
CREATE TABLE ledger.account_balances (
  tenant_id      UUID        NOT NULL,
  account_id     UUID        NOT NULL,
  currency_code  CHAR(3)     NOT NULL,
  debit_total    BIGINT      NOT NULL DEFAULT 0,
  credit_total   BIGINT      NOT NULL DEFAULT 0,
  last_line_seq  BIGINT      NOT NULL DEFAULT 0,
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT pk_ledger_account_balances PRIMARY KEY (account_id),
  CONSTRAINT fk_account_balances__account
    FOREIGN KEY (tenant_id, account_id) REFERENCES ledger.accounts (tenant_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT ck_account_balances__non_neg CHECK (debit_total >= 0 AND credit_total >= 0)
) WITH (fillfactor = 70); -- Optimize HOT updates on balance rows

-- 3. Journal Entries (Header — immutable once posted)
CREATE TABLE ledger.journal_entries (
  id                UUID        NOT NULL,
  tenant_id         UUID        NOT NULL,
  idempotency_key   TEXT        NOT NULL,
  entry_type        TEXT        NOT NULL,       -- e.g. 'payment_capture', 'refund', 'invoice_issue', 'payout'
  description       TEXT        NOT NULL,
  effective_date    DATE        NOT NULL,       -- Accounting period date
  reverses_entry_id UUID,                       -- Points to original entry if this is a reversal
  source_ref_type   TEXT,                       -- e.g. 'invoice', 'payment_intent'
  source_ref_id     TEXT,
  posted_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_by        UUID,
  prev_entry_hash   BYTEA,                      -- Optional SHA-256 tamper-evidence chain per tenant
  entry_hash        BYTEA,

  CONSTRAINT pk_ledger_journal_entries PRIMARY KEY (id),
  CONSTRAINT uq_journal_entries__tenant_id_id UNIQUE (tenant_id, id),
  CONSTRAINT uq_journal_entries__tenant_idem UNIQUE (tenant_id, idempotency_key),
  CONSTRAINT uq_journal_entries__reverses UNIQUE (reverses_entry_id), -- Prevent double-reversal!
  CONSTRAINT fk_journal_entries__reverses
    FOREIGN KEY (tenant_id, reverses_entry_id) REFERENCES ledger.journal_entries (tenant_id, id)
    ON DELETE RESTRICT
);

-- 4. Journal Lines (Postings — strictly append-only)
CREATE TABLE ledger.journal_lines (
  line_seq         BIGINT      GENERATED ALWAYS AS IDENTITY,
  id               UUID        NOT NULL,
  tenant_id        UUID        NOT NULL,
  journal_entry_id UUID        NOT NULL,
  account_id       UUID        NOT NULL,
  currency_code    CHAR(3)     NOT NULL,
  direction        TEXT        NOT NULL,
  amount_minor     BIGINT      NOT NULL,
  memo             TEXT,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT pk_ledger_journal_lines PRIMARY KEY (line_seq),
  CONSTRAINT uq_journal_lines__id UNIQUE (id),
  CONSTRAINT fk_journal_lines__entry
    FOREIGN KEY (tenant_id, journal_entry_id) REFERENCES ledger.journal_entries (tenant_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT fk_journal_lines__account
    FOREIGN KEY (tenant_id, account_id) REFERENCES ledger.accounts (tenant_id, id)
    ON DELETE RESTRICT,
  CONSTRAINT ck_journal_lines__direction CHECK (direction IN ('debit', 'credit')),
  CONSTRAINT ck_journal_lines__positive_amount CHECK (amount_minor > 0),
  CONSTRAINT ck_journal_lines__currency CHECK (currency_code ~ '^[A-Z]{3}$')
);

CREATE INDEX idx_journal_lines__tenant_account_seq
  ON ledger.journal_lines (tenant_id, account_id, line_seq DESC);
CREATE INDEX idx_journal_lines__tenant_entry
  ON ledger.journal_lines (tenant_id, journal_entry_id);
```

---

## 3. Enforcing Immutability & Balanced Postings in PostgreSQL

### Trigger 1: Block UPDATE / DELETE / TRUNCATE
```sql
CREATE OR REPLACE FUNCTION ledger.trg_fn_forbid_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE EXCEPTION 'Ledger table %.% is immutable; insert a reversing entry instead',
    TG_TABLE_SCHEMA, TG_TABLE_NAME
    USING ERRCODE = 'integrity_constraint_violation';
END;
$$;

CREATE TRIGGER trg_journal_entries__immutable
  BEFORE UPDATE OR DELETE ON ledger.journal_entries
  FOR EACH ROW EXECUTE FUNCTION ledger.trg_fn_forbid_mutation();

CREATE TRIGGER trg_journal_lines__immutable
  BEFORE UPDATE OR DELETE ON ledger.journal_lines
  FOR EACH ROW EXECUTE FUNCTION ledger.trg_fn_forbid_mutation();

-- Also block TRUNCATE for non-superusers:
CREATE TRIGGER trg_journal_lines__no_truncate
  BEFORE TRUNCATE ON ledger.journal_lines
  FOR EACH STATEMENT EXECUTE FUNCTION ledger.trg_fn_forbid_mutation();

-- And revoke privileges at role layer (defense in depth):
REVOKE UPDATE, DELETE, TRUNCATE ON ledger.journal_entries, ledger.journal_lines FROM app_runtime;
```

### Trigger 2: Deferred Balance Check at `COMMIT`
Using `DEFERRABLE INITIALLY DEFERRED` guarantees **no unbalanced journal entry can ever commit**, even if written by an ad-hoc script!

```sql
CREATE OR REPLACE FUNCTION ledger.trg_fn_assert_entry_balanced()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_line_count INT;
  v_imbalance  RECORD;
BEGIN
  -- Must have at least 2 lines
  SELECT count(*) INTO v_line_count
  FROM ledger.journal_lines
  WHERE journal_entry_id = NEW.journal_entry_id;

  IF v_line_count < 2 THEN
    RAISE EXCEPTION 'Journal entry % must have at least 2 lines (found %)',
      NEW.journal_entry_id, v_line_count
      USING ERRCODE = 'integrity_constraint_violation';
  END IF;

  -- Every currency must sum to exactly zero (debits - credits = 0)
  SELECT currency_code,
         SUM(CASE WHEN direction = 'debit' THEN amount_minor ELSE -amount_minor END) AS net
    INTO v_imbalance
  FROM ledger.journal_lines
  WHERE journal_entry_id = NEW.journal_entry_id
  GROUP BY currency_code
  HAVING SUM(CASE WHEN direction = 'debit' THEN amount_minor ELSE -amount_minor END) <> 0
  LIMIT 1;

  IF FOUND THEN
    RAISE EXCEPTION 'Journal entry % is unbalanced in currency % (net = %)',
      NEW.journal_entry_id, v_imbalance.currency_code, v_imbalance.net
      USING ERRCODE = 'integrity_constraint_violation';
  END IF;

  -- Ensure line currency matches account currency
  IF EXISTS (
    SELECT 1
    FROM ledger.journal_lines l
    JOIN ledger.accounts a ON a.id = l.account_id
    WHERE l.journal_entry_id = NEW.journal_entry_id
      AND l.currency_code <> a.currency_code
  ) THEN
    RAISE EXCEPTION 'Currency mismatch between journal line and account in entry %',
      NEW.journal_entry_id
      USING ERRCODE = 'integrity_constraint_violation';
  END IF;

  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_journal_lines__assert_balanced
  AFTER INSERT ON ledger.journal_lines
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW
  EXECUTE FUNCTION ledger.trg_fn_assert_entry_balanced();
```

> **Note for extreme write throughput (>5,000 entries/sec):** Avoid firing the trigger on every single line twice when a transaction posts 50 lines—attach it on `ledger.journal_entries` (`AFTER INSERT`, `DEFERRABLE INITIALLY DEFERRED`, referencing `NEW.id`), so it runs **exactly once per journal entry at commit**!

---

## 4. Deadlock-Free Posting Pattern & Overdraft Guard

When posting funds transfer between Account A and Account B:
1. Lock all involved `account_balances` rows in **ascending `account_id` order** (`ORDER BY account_id ASC FOR UPDATE`).
2. Check overdraft invariant (`allow_negative = false`) against the **locked** balance row before committing.
3. Insert `journal_entries` (with unique `idempotency_key` — `ON CONFLICT DO NOTHING` returns existing entry safely!).
4. Insert `journal_lines`.
5. Update `account_balances` totals and `last_line_seq`.
6. Write event to `core.outbox_events` in the **same transaction**.
7. Commit (deferred trigger verifies zero-sum invariant).

**Hot Account Contention (e.g., global `platform_revenue` account):**
If thousands of concurrent checkouts credit a single revenue account, locking that row serializes all checkouts! Solutions:
- **Sub-account sharding:** Shard the hot internal account into 16–64 buckets (`REVENUE-USD-00` .. `REVENUE-USD-63`), pick bucket via `hash(entry_id) % 64`, and sum across buckets in reporting.
- Or update platform/revenue summary balances asynchronously via append-only batch rollup (since internal revenue never overdrafts!).

---

## 5. Accounting Period Close & Daily Reconciliation

- Maintain `ledger.accounting_periods (tenant_id, period_month, status)` with `status IN ('open', 'closed')`. Block backdated postings into closed periods via trigger/app check; adjustments post to the current open period.
- **Automated Daily Reconciliation Job (must alert PagerDuty on ANY nonzero drift!):**
  ```sql
  -- Compare cached account_balances against immutable sum of journal_lines
  WITH computed AS (
    SELECT
      tenant_id,
      account_id,
      currency_code,
      SUM(CASE WHEN direction = 'debit'  THEN amount_minor ELSE 0 END) AS calc_debit,
      SUM(CASE WHEN direction = 'credit' THEN amount_minor ELSE 0 END) AS calc_credit
    FROM ledger.journal_lines
    GROUP BY tenant_id, account_id, currency_code
  )
  SELECT b.account_id, b.debit_total, c.calc_debit, b.credit_total, c.calc_credit
  FROM ledger.account_balances b
  FULL OUTER JOIN computed c USING (tenant_id, account_id, currency_code)
  WHERE COALESCE(b.debit_total, -1) <> COALESCE(c.calc_debit, -1)
     OR COALESCE(b.credit_total, -1) <> COALESCE(c.calc_credit, -1);
  ```
- Reconcile external processor balances (Stripe/bank statements) against internal settlement clearing accounts daily.
