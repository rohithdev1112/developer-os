-- =============================================================================
-- Immutable Double-Entry Accounting Ledger Template (PostgreSQL 16+)
-- Guarantees:
--   1. Integer minor units (BIGINT) — zero IEEE-754 floating-point errors.
--   2. Every posted journal entry satisfies SUM(debit) = SUM(credit) > 0 per currency.
--   3. Posted entries and their lines are IMMUTABLE (no UPDATE/DELETE);
--      corrections are recorded strictly via reversal entries.
--   4. Idempotency key prevents duplicate posting on retries/webhooks.
--   5. Tenant-scoped with composite same-tenant foreign keys.
-- =============================================================================

BEGIN;

SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

-- -----------------------------------------------------------------------------
-- 1. Chart of Accounts
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.ledger_accounts (
  id             UUID          NOT NULL DEFAULT gen_random_uuid(),
  tenant_id      UUID          NOT NULL,
  code           VARCHAR(32)   NOT NULL,
  name           VARCHAR(160)  NOT NULL,
  account_type   VARCHAR(16)   NOT NULL,
  normal_balance VARCHAR(6)    NOT NULL,
  currency       CHAR(3)       NOT NULL,
  is_active      BOOLEAN       NOT NULL DEFAULT TRUE,
  created_at     TIMESTAMPTZ   NOT NULL DEFAULT NOW(),

  CONSTRAINT pk_ledger_accounts PRIMARY KEY (id),
  CONSTRAINT fk_ledger_accounts_tenant
    FOREIGN KEY (tenant_id) REFERENCES public.tenants (id) ON DELETE RESTRICT,
  CONSTRAINT ux_ledger_accounts_tenant_id_pair UNIQUE (tenant_id, id),
  CONSTRAINT ux_ledger_accounts_tenant_code UNIQUE (tenant_id, code),
  CONSTRAINT ux_ledger_accounts_tenant_id_currency UNIQUE (tenant_id, id, currency),
  CONSTRAINT chk_ledger_accounts_type
    CHECK (account_type IN ('asset', 'liability', 'equity', 'revenue', 'expense')),
  CONSTRAINT chk_ledger_accounts_normal_balance
    CHECK (normal_balance IN ('debit', 'credit')),
  CONSTRAINT chk_ledger_accounts_normal_consistency
    CHECK (
      (account_type IN ('asset', 'expense') AND normal_balance = 'debit')
      OR (account_type IN ('liability', 'equity', 'revenue') AND normal_balance = 'credit')
    ),
  CONSTRAINT chk_ledger_accounts_currency_iso
    CHECK (currency ~ '^[A-Z]{3}$')
);

-- -----------------------------------------------------------------------------
-- 2. Journal Entries (header — append-only once posted)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.journal_entries (
  id                    UUID          NOT NULL DEFAULT gen_random_uuid(),
  tenant_id             UUID          NOT NULL,
  idempotency_key       VARCHAR(128)  NOT NULL,
  status                VARCHAR(16)   NOT NULL DEFAULT 'draft',
  description           VARCHAR(500)  NOT NULL,
  reference_type        VARCHAR(64)   NOT NULL,
  reference_id          UUID          NOT NULL,
  reverses_entry_id     UUID          NULL,
  occurred_at           TIMESTAMPTZ   NOT NULL,
  posted_at             TIMESTAMPTZ   NULL,
  created_by            UUID          NOT NULL,
  created_at            TIMESTAMPTZ   NOT NULL DEFAULT NOW(),

  CONSTRAINT pk_journal_entries PRIMARY KEY (id),
  CONSTRAINT fk_journal_entries_tenant
    FOREIGN KEY (tenant_id) REFERENCES public.tenants (id) ON DELETE RESTRICT,
  CONSTRAINT fk_journal_entries_created_by
    FOREIGN KEY (created_by) REFERENCES public.users (id) ON DELETE RESTRICT,
  CONSTRAINT ux_journal_entries_tenant_id_pair UNIQUE (tenant_id, id),
  CONSTRAINT ux_journal_entries_tenant_idempotency UNIQUE (tenant_id, idempotency_key),
  CONSTRAINT fk_journal_entries_reverses
    FOREIGN KEY (tenant_id, reverses_entry_id)
    REFERENCES public.journal_entries (tenant_id, id) ON DELETE RESTRICT,
  CONSTRAINT ux_journal_entries_single_reversal
    UNIQUE (tenant_id, reverses_entry_id),
  CONSTRAINT chk_journal_entries_status
    CHECK (status IN ('draft', 'posted')),
  CONSTRAINT chk_journal_entries_posted_at
    CHECK (
      (status = 'draft' AND posted_at IS NULL)
      OR (status = 'posted' AND posted_at IS NOT NULL)
    ),
  CONSTRAINT chk_journal_entries_no_self_reverse
    CHECK (reverses_entry_id IS NULL OR reverses_entry_id <> id),
  CONSTRAINT chk_journal_entries_desc_nonempty
    CHECK (btrim(description) <> '')
);

CREATE INDEX IF NOT EXISTS idx_journal_entries_tenant_ref
  ON public.journal_entries (tenant_id, reference_type, reference_id);

CREATE INDEX IF NOT EXISTS idx_journal_entries_tenant_occurred
  ON public.journal_entries (tenant_id, occurred_at DESC, id DESC)
  WHERE status = 'posted';

-- -----------------------------------------------------------------------------
-- 3. Journal Lines (strictly positive minor units, single side per row)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.journal_lines (
  id                UUID          NOT NULL DEFAULT gen_random_uuid(),
  tenant_id         UUID          NOT NULL,
  journal_entry_id  UUID          NOT NULL,
  account_id        UUID          NOT NULL,
  currency          CHAR(3)       NOT NULL,
  direction         VARCHAR(6)    NOT NULL,
  amount_minor      BIGINT        NOT NULL,
  memo              VARCHAR(240)  NULL,
  created_at        TIMESTAMPTZ   NOT NULL DEFAULT NOW(),

  CONSTRAINT pk_journal_lines PRIMARY KEY (id),
  CONSTRAINT fk_journal_lines_entry
    FOREIGN KEY (tenant_id, journal_entry_id)
    REFERENCES public.journal_entries (tenant_id, id) ON DELETE RESTRICT,
  CONSTRAINT fk_journal_lines_account_currency
    FOREIGN KEY (tenant_id, account_id, currency)
    REFERENCES public.ledger_accounts (tenant_id, id, currency) ON DELETE RESTRICT,
  CONSTRAINT chk_journal_lines_direction
    CHECK (direction IN ('debit', 'credit')),
  CONSTRAINT chk_journal_lines_amount_positive
    CHECK (amount_minor > 0),
  CONSTRAINT chk_journal_lines_currency_iso
    CHECK (currency ~ '^[A-Z]{3}$')
);

CREATE INDEX IF NOT EXISTS idx_journal_lines_entry
  ON public.journal_lines (tenant_id, journal_entry_id);

CREATE INDEX IF NOT EXISTS idx_journal_lines_account_created
  ON public.journal_lines (tenant_id, account_id, created_at DESC);

-- -----------------------------------------------------------------------------
-- 4. Immutability & Balanced-Posting Triggers
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.prevent_posted_journal_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'DELETE' AND OLD.status = 'posted' THEN
    RAISE EXCEPTION 'Posted journal entry % cannot be deleted; post a reversal entry.', OLD.id
      USING ERRCODE = 'integrity_constraint_violation';
  END IF;

  IF TG_OP = 'UPDATE' AND OLD.status = 'posted' THEN
    RAISE EXCEPTION 'Posted journal entry % is immutable; post a reversal entry.', OLD.id
      USING ERRCODE = 'integrity_constraint_violation';
  END IF;

  RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE OR REPLACE FUNCTION public.prevent_posted_line_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_status VARCHAR(16);
  v_entry_id UUID;
BEGIN
  v_entry_id := COALESCE(NEW.journal_entry_id, OLD.journal_entry_id);

  SELECT status INTO v_status
  FROM public.journal_entries
  WHERE id = v_entry_id;

  IF v_status = 'posted' THEN
    RAISE EXCEPTION 'Lines of posted journal entry % are immutable.', v_entry_id
      USING ERRCODE = 'integrity_constraint_violation';
  END IF;

  RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE OR REPLACE FUNCTION public.enforce_balanced_journal_posting()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_line_count INTEGER;
  v_imbalanced RECORD;
BEGIN
  IF NEW.status <> 'posted' THEN
    RETURN NEW;
  END IF;

  SELECT COUNT(*) INTO v_line_count
  FROM public.journal_lines
  WHERE tenant_id = NEW.tenant_id
    AND journal_entry_id = NEW.id;

  IF v_line_count < 2 THEN
    RAISE EXCEPTION 'Journal entry % must have at least 2 lines before posting.', NEW.id
      USING ERRCODE = 'check_violation';
  END IF;

  SELECT
    currency,
    SUM(CASE WHEN direction = 'debit'  THEN amount_minor ELSE 0 END) AS total_debit,
    SUM(CASE WHEN direction = 'credit' THEN amount_minor ELSE 0 END) AS total_credit
  INTO v_imbalanced
  FROM public.journal_lines
  WHERE tenant_id = NEW.tenant_id
    AND journal_entry_id = NEW.id
  GROUP BY currency
  HAVING SUM(CASE WHEN direction = 'debit'  THEN amount_minor ELSE 0 END)
      <> SUM(CASE WHEN direction = 'credit' THEN amount_minor ELSE 0 END)
      OR SUM(CASE WHEN direction = 'debit'  THEN amount_minor ELSE 0 END) <= 0
  LIMIT 1;

  IF FOUND THEN
    RAISE EXCEPTION
      'Journal entry % is unbalanced for currency %: debit=% credit=%',
      NEW.id, v_imbalanced.currency, v_imbalanced.total_debit, v_imbalanced.total_credit
      USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_journal_entries_immutable ON public.journal_entries;
CREATE TRIGGER trg_journal_entries_immutable
  BEFORE UPDATE OR DELETE ON public.journal_entries
  FOR EACH ROW
  EXECUTE FUNCTION public.prevent_posted_journal_mutation();

DROP TRIGGER IF EXISTS trg_journal_entries_balanced_post ON public.journal_entries;
CREATE TRIGGER trg_journal_entries_balanced_post
  BEFORE INSERT OR UPDATE OF status ON public.journal_entries
  FOR EACH ROW
  WHEN (NEW.status = 'posted')
  EXECUTE FUNCTION public.enforce_balanced_journal_posting();

DROP TRIGGER IF EXISTS trg_journal_lines_immutable ON public.journal_lines;
CREATE TRIGGER trg_journal_lines_immutable
  BEFORE INSERT OR UPDATE OR DELETE ON public.journal_lines
  FOR EACH ROW
  EXECUTE FUNCTION public.prevent_posted_line_mutation();

-- -----------------------------------------------------------------------------
-- 5. Read-only account balance view (posted entries only)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.v_ledger_account_balances AS
WITH posted_lines AS (
  SELECT
    l.tenant_id,
    l.account_id,
    l.direction,
    l.amount_minor
  FROM public.journal_lines l
  INNER JOIN public.journal_entries e
    ON e.tenant_id = l.tenant_id
   AND e.id = l.journal_entry_id
  WHERE e.status = 'posted'
)
SELECT
  a.tenant_id,
  a.id AS account_id,
  a.code,
  a.currency,
  a.normal_balance,
  COALESCE(SUM(
    CASE
      WHEN pl.direction = a.normal_balance THEN pl.amount_minor
      WHEN pl.direction IS NOT NULL THEN -pl.amount_minor
      ELSE 0
    END
  ), 0)::BIGINT AS balance_minor
FROM public.ledger_accounts a
LEFT JOIN posted_lines pl
  ON pl.tenant_id = a.tenant_id
 AND pl.account_id = a.id
GROUP BY a.tenant_id, a.id, a.code, a.currency, a.normal_balance;

COMMIT;

-- =============================================================================
-- Pair this schema with templates/database/rls-policy-template.sql on all 3 tables.
-- =============================================================================
