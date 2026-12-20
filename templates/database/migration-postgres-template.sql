-- =============================================================================
-- PostgreSQL 16+ Idempotent Expand-Contract Migration Template
-- File:    YYYYMMDDHHMMSS_create_<resource_name>.sql
-- Safety:  Bounded lock/statement timeouts, strict constraints, tenant scoping,
--          optimistic locking, partial unique index, updated_at trigger.
-- Replace: <resource_name>, <table_name> before executing.
-- Note:    For very large existing tables, run CREATE INDEX CONCURRENTLY outside
--          a transaction block.
-- =============================================================================

BEGIN;

SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

-- Ensure UUID generation helper is available (built-in on PG 13+, pgcrypto fallback if needed)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- -----------------------------------------------------------------------------
-- 1. Shared updated_at trigger function (idempotent)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := NOW();
  RETURN NEW;
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. Main tenant-scoped table
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.<table_name> (
  id             UUID          NOT NULL DEFAULT gen_random_uuid(),
  tenant_id      UUID          NOT NULL,
  external_ref   VARCHAR(128)  NOT NULL,
  name           VARCHAR(200)  NOT NULL,
  status         VARCHAR(32)   NOT NULL DEFAULT 'draft',
  amount_minor   BIGINT        NOT NULL DEFAULT 0,
  currency       CHAR(3)       NOT NULL DEFAULT 'USD',
  version        INTEGER       NOT NULL DEFAULT 1,
  metadata       JSONB         NOT NULL DEFAULT '{}'::jsonb,
  created_by     UUID          NOT NULL,
  updated_by     UUID          NOT NULL,
  created_at     TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
  updated_at     TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
  deleted_at     TIMESTAMPTZ   NULL,

  CONSTRAINT pk_<table_name> PRIMARY KEY (id),
  CONSTRAINT fk_<table_name>_tenant
    FOREIGN KEY (tenant_id) REFERENCES public.tenants (id) ON DELETE RESTRICT,
  CONSTRAINT fk_<table_name>_created_by
    FOREIGN KEY (created_by) REFERENCES public.users (id) ON DELETE RESTRICT,
  CONSTRAINT fk_<table_name>_updated_by
    FOREIGN KEY (updated_by) REFERENCES public.users (id) ON DELETE RESTRICT,
  CONSTRAINT chk_<table_name>_name_nonempty
    CHECK (btrim(name) <> ''),
  CONSTRAINT chk_<table_name>_external_ref_nonempty
    CHECK (btrim(external_ref) <> ''),
  CONSTRAINT chk_<table_name>_status
    CHECK (status IN ('draft', 'active', 'archived')),
  CONSTRAINT chk_<table_name>_amount_nonnegative
    CHECK (amount_minor >= 0),
  CONSTRAINT chk_<table_name>_currency_iso
    CHECK (currency ~ '^[A-Z]{3}$'),
  CONSTRAINT chk_<table_name>_version_positive
    CHECK (version >= 1),
  CONSTRAINT chk_<table_name>_metadata_object
    CHECK (jsonb_typeof(metadata) = 'object')
);

-- Composite unique key target allows child tables to enforce same-tenant FKs
CREATE UNIQUE INDEX IF NOT EXISTS ux_<table_name>_tenant_id_pair
  ON public.<table_name> (tenant_id, id);

-- Active-record uniqueness scoped per tenant (ignores soft-deleted rows)
CREATE UNIQUE INDEX IF NOT EXISTS ux_<table_name>_tenant_external_ref_active
  ON public.<table_name> (tenant_id, external_ref)
  WHERE deleted_at IS NULL;

-- Keyset pagination hot path: WHERE tenant_id = $1 AND status = $2 AND deleted_at IS NULL ORDER BY created_at DESC, id DESC
CREATE INDEX IF NOT EXISTS idx_<table_name>_tenant_status_created_id
  ON public.<table_name> (tenant_id, status, created_at DESC, id DESC)
  WHERE deleted_at IS NULL;

-- Supporting FK index for audit/owner queries
CREATE INDEX IF NOT EXISTS idx_<table_name>_tenant_created_by
  ON public.<table_name> (tenant_id, created_by);

-- Optional GIN index only if JSONB containment queries are required
-- CREATE INDEX IF NOT EXISTS idx_<table_name>_metadata_gin
--   ON public.<table_name> USING GIN (metadata jsonb_path_ops);

-- -----------------------------------------------------------------------------
-- 3. Trigger attachment (idempotent)
-- -----------------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_<table_name>_set_updated_at ON public.<table_name>;
CREATE TRIGGER trg_<table_name>_set_updated_at
  BEFORE UPDATE ON public.<table_name>
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- -----------------------------------------------------------------------------
-- 4. Least-privilege role grants (adapt role names to environment)
-- -----------------------------------------------------------------------------
-- REVOKE ALL ON TABLE public.<table_name> FROM PUBLIC;
-- GRANT SELECT, INSERT, UPDATE ON TABLE public.<table_name> TO app_runtime;
-- GRANT DELETE ON TABLE public.<table_name> TO app_admin;

COMMIT;

-- =============================================================================
-- ROLLBACK (Execute manually only after verifying zero dependent writes)
-- =============================================================================
-- BEGIN;
-- SET LOCAL lock_timeout = '3s';
-- DROP TRIGGER IF EXISTS trg_<table_name>_set_updated_at ON public.<table_name>;
-- DROP TABLE IF EXISTS public.<table_name>;
-- COMMIT;
