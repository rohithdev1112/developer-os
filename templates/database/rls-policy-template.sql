-- =============================================================================
-- PostgreSQL Row-Level Security (RLS) Fail-Closed Multi-Tenant Policy Template
-- Security:
--   1. Runtime DB role MUST NOT be a superuser and MUST NOT have BYPASSRLS.
--   2. FORCE ROW LEVEL SECURITY ensures even the table owner is subject to RLS.
--   3. Missing/unset `app.current_tenant_id` fails CLOSED (returns zero rows /
--      rejects inserts and updates) via NULLIF + strict UUID cast.
--   4. Always set context inside a transaction using SET LOCAL:
--        SELECT set_config('app.current_tenant_id', $1, true);
--      Connection pooling (PgBouncer transaction mode) clears it automatically
--      on COMMIT/ROLLBACK, preventing cross-tenant leakage.
-- Replace: <table_name>, <app_runtime_role> before executing.
-- =============================================================================

BEGIN;

SET LOCAL lock_timeout = '3s';

-- -----------------------------------------------------------------------------
-- 1. Safe tenant context accessor function (returns NULL when unset/blank)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.current_tenant_id()
RETURNS UUID
LANGUAGE sql
STABLE
PARALLEL SAFE
AS $$
  SELECT CASE
    WHEN NULLIF(btrim(current_setting('app.current_tenant_id', true)), '') IS NULL THEN NULL
    ELSE current_setting('app.current_tenant_id', true)::uuid
  END;
$$;

-- Lock down execute privileges explicitly
REVOKE ALL ON FUNCTION public.current_tenant_id() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.current_tenant_id() TO <app_runtime_role>;

-- -----------------------------------------------------------------------------
-- 2. Enable and FORCE RLS on target table
-- -----------------------------------------------------------------------------
ALTER TABLE public.<table_name> ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.<table_name> FORCE ROW LEVEL SECURITY;

-- -----------------------------------------------------------------------------
-- 3. Drop existing policies for idempotency
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS <table_name>_tenant_select ON public.<table_name>;
DROP POLICY IF EXISTS <table_name>_tenant_insert ON public.<table_name>;
DROP POLICY IF EXISTS <table_name>_tenant_update ON public.<table_name>;
DROP POLICY IF EXISTS <table_name>_tenant_delete ON public.<table_name>;

-- -----------------------------------------------------------------------------
-- 4. Explicit per-command policies (fail-closed)
-- -----------------------------------------------------------------------------
CREATE POLICY <table_name>_tenant_select
  ON public.<table_name>
  FOR SELECT
  TO <app_runtime_role>
  USING (
    public.current_tenant_id() IS NOT NULL
    AND tenant_id = public.current_tenant_id()
  );

CREATE POLICY <table_name>_tenant_insert
  ON public.<table_name>
  FOR INSERT
  TO <app_runtime_role>
  WITH CHECK (
    public.current_tenant_id() IS NOT NULL
    AND tenant_id = public.current_tenant_id()
  );

CREATE POLICY <table_name>_tenant_update
  ON public.<table_name>
  FOR UPDATE
  TO <app_runtime_role>
  USING (
    public.current_tenant_id() IS NOT NULL
    AND tenant_id = public.current_tenant_id()
  )
  WITH CHECK (
    public.current_tenant_id() IS NOT NULL
    AND tenant_id = public.current_tenant_id()
  );

CREATE POLICY <table_name>_tenant_delete
  ON public.<table_name>
  FOR DELETE
  TO <app_runtime_role>
  USING (
    public.current_tenant_id() IS NOT NULL
    AND tenant_id = public.current_tenant_id()
  );

-- -----------------------------------------------------------------------------
-- 5. Least-privilege role verification reminder
-- -----------------------------------------------------------------------------
-- Ensure runtime role has NOBYPASSRLS:
--   ALTER ROLE <app_runtime_role> NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS;
--
-- Application transaction pattern (Node pg / Prisma / PDO):
--   BEGIN;
--   SELECT set_config('app.current_tenant_id', $1, true);
--   SELECT set_config('app.current_actor_id',  $2, true);
--   -- ... execute parameterized tenant-scoped queries ...
--   COMMIT;

COMMIT;

-- =============================================================================
-- ISOLATION SMOKE TEST (Run in staging/CI with <app_runtime_role>)
-- =============================================================================
-- 1. Unset tenant returns 0 rows:
--    BEGIN; RESET app.current_tenant_id; SELECT count(*) FROM public.<table_name>; ROLLBACK;
-- 2. Tenant A cannot read or update Tenant B rows.
-- 3. Tenant A INSERT with Tenant B's tenant_id raises SQLSTATE 42501 (insufficient_privilege).
