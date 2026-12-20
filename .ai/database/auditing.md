# Database Auditing & Immutable Audit Trails

> **Scope:** Application-level business audit events, PostgreSQL row-level change capture, `pgaudit`, tamper-evidence hash chains, and PII-safe logging for SOC 2, ISO 27001, PCI-DSS, and financial ERP/CRM compliance.  
> **Key Distinction:** *Audit logs* answer **"who changed what, from where, when, and why?"** for security & compliance. Do **not** confuse them with debug logs or soft-delete columns.

---

## 1. Two-Layer Audit Architecture

| Layer | Captures | Mechanism | Retention |
|---|---|---|---|
| **Domain / Business Audit Log** | User/API mutations with actor, tenant, IP, request ID, reason, before/after diff | Explicit append-only `audit.events` table written **in the same DB transaction** (or trigger reading txn-local `app.*` context) | 1–7 years (tier & regulation dependent) |
| **Engine / Privileged Access Log** | DBA DDL, role grants, failed logins, superuser reads | `pgaudit` (PG), Enterprise/Percona Audit Plugin (MySQL), Atlas/MongoDB Auditing | 90 days hot -> 1–7 years WORM archive (S3 Object Lock) |

---

## 2. Canonical Append-Only Audit Table (PostgreSQL 16/17)

```sql
CREATE SCHEMA IF NOT EXISTS audit;

CREATE TABLE audit.events (
  id             BIGINT      GENERATED ALWAYS AS IDENTITY,
  event_id       UUID        NOT NULL,
  tenant_id      UUID,                             -- NULL only for system/platform events
  actor_type     TEXT        NOT NULL,             -- 'user', 'api_key', 'system', 'support_impersonation'
  actor_id       TEXT        NOT NULL,
  impersonator_id TEXT,                            -- Populated if admin acted on behalf of user!
  request_id     TEXT,                             -- Correlation / trace ID
  source_ip      INET,
  user_agent     TEXT,
  action         TEXT        NOT NULL,             -- e.g. 'invoice.issued', 'role.granted', 'user.deleted'
  entity_type    TEXT        NOT NULL,
  entity_id      TEXT        NOT NULL,
  before_state   JSONB,                            -- Redacted snapshot (NO passwords/tokens/raw PAN!)
  after_state    JSONB,
  changed_fields TEXT[],
  metadata       JSONB       NOT NULL DEFAULT '{}'::jsonb,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),

  CONSTRAINT pk_audit_events PRIMARY KEY (id, created_at),
  CONSTRAINT ck_audit_events__actor_type
    CHECK (actor_type IN ('user', 'api_key', 'system', 'support_impersonation'))
) PARTITION BY RANGE (created_at);

CREATE INDEX idx_audit_events__tenant_created
  ON audit.events (tenant_id, created_at DESC);
CREATE INDEX idx_audit_events__entity
  ON audit.events (tenant_id, entity_type, entity_id, created_at DESC);
CREATE INDEX brin_audit_events__created_at
  ON audit.events USING brin (created_at);

-- RLS: tenant admins may read only their own tenant's audit events
ALTER TABLE audit.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit.events FORCE ROW LEVEL SECURITY;

CREATE POLICY p_audit_events__tenant_read
  ON audit.events FOR SELECT TO app_runtime
  USING (tenant_id = (SELECT NULLIF(current_setting('app.current_tenant_id', true), '')::uuid));

CREATE POLICY p_audit_events__insert_only
  ON audit.events FOR INSERT TO app_runtime
  WITH CHECK (tenant_id IS NOT DISTINCT FROM (SELECT NULLIF(current_setting('app.current_tenant_id', true), '')::uuid));
```

### Enforce Append-Only Immutability
```sql
REVOKE UPDATE, DELETE, TRUNCATE ON audit.events FROM app_runtime;

CREATE OR REPLACE FUNCTION audit.trg_fn_block_mutation()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'audit.events is strictly append-only'
    USING ERRCODE = 'integrity_constraint_violation';
END;
$$;

CREATE TRIGGER trg_audit_events__no_upd_del
  BEFORE UPDATE OR DELETE ON audit.events
  FOR EACH ROW EXECUTE FUNCTION audit.trg_fn_block_mutation();
```

---

## 3. Automatic Row-Level Change Trigger (PostgreSQL)

Use for high-compliance tables (permissions, bank accounts, pricing rules, tax rates) where even out-of-band SQL scripts must be captured. Attach with a **redaction list** so secrets never land in `audit.events`!

```sql
CREATE OR REPLACE FUNCTION audit.trg_fn_capture_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, audit
AS $$
DECLARE
  v_redact  TEXT[] := COALESCE(TG_ARGV, ARRAY[]::TEXT[]);
  v_before  JSONB;
  v_after   JSONB;
  v_changed TEXT[];
  v_tenant  UUID;
BEGIN
  IF TG_OP IN ('UPDATE', 'DELETE') THEN
    v_before := to_jsonb(OLD) - v_redact;
  END IF;
  IF TG_OP IN ('INSERT', 'UPDATE') THEN
    v_after := to_jsonb(NEW) - v_redact;
  END IF;

  -- Skip no-op updates
  IF TG_OP = 'UPDATE' AND v_before IS NOT DISTINCT FROM v_after THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'UPDATE' THEN
    SELECT array_agg(k) INTO v_changed
    FROM jsonb_object_keys(v_after) AS k
    WHERE v_before -> k IS DISTINCT FROM v_after -> k;
  END IF;

  v_tenant := NULLIF(COALESCE(v_after->>'tenant_id', v_before->>'tenant_id',
                              current_setting('app.current_tenant_id', true)), '')::uuid;

  INSERT INTO audit.events (
    event_id, tenant_id, actor_type, actor_id, request_id,
    action, entity_type, entity_id, before_state, after_state, changed_fields
  ) VALUES (
    gen_random_uuid(),
    v_tenant,
    COALESCE(NULLIF(current_setting('app.actor_type', true), ''), 'system'),
    COALESCE(NULLIF(current_setting('app.actor_id', true), ''), session_user),
    NULLIF(current_setting('app.request_id', true), ''),
    TG_TABLE_SCHEMA || '.' || TG_TABLE_NAME || '.' || lower(TG_OP),
    TG_TABLE_SCHEMA || '.' || TG_TABLE_NAME,
    COALESCE(v_after->>'id', v_before->>'id', ''),
    v_before,
    v_after,
    v_changed
  );

  RETURN COALESCE(NEW, OLD);
END;
$$;

-- Attach passing sensitive columns to exclude:
CREATE TRIGGER trg_users__audit
  AFTER INSERT OR UPDATE OR DELETE ON core.users
  FOR EACH ROW
  EXECUTE FUNCTION audit.trg_fn_capture_change('password_hash', 'mfa_secret_encrypted', 'recovery_codes');
```

> **Security Note:** Always set `SET search_path = pg_catalog, audit` on `SECURITY DEFINER` functions to prevent search-path hijacking attacks!

---

## 4. What Must NEVER Enter Audit Logs

- Plaintext passwords, password hashes, MFA/TOTP seeds, recovery codes.
- API keys, JWTs, session tokens, OAuth refresh tokens, webhook signing secrets.
- Full payment card PANs, CVVs, raw bank routing+account numbers (store masked last 4 only).
- Raw SSNs/national IDs (store hashed fingerprint or reference token only).

---

## 5. Tamper-Evidence & External WORM Archival

Database triggers stop `app_runtime`, not a compromised cloud superuser. For high-assurance compliance (SOC 2 / financial):
1. Stream closed hourly/daily `audit.events` partitions (Parquet/JSONL) to **S3 Object Lock (Compliance Mode)** / GCS Bucket Lock in a **separate AWS/GCP security account** with no delete permissions for production admins.
2. Optional **hash chaining** per tenant (`entry_hash = sha256(prev_hash || canonical_event_json)`), verified periodically by an independent integrity auditor.
3. Enable `pgaudit` on PostgreSQL for DDL & role administration:
   ```ini
   pgaudit.log = 'ddl, role, write'   # Avoid 'read, all' on high-QPS OLTP (huge log volume!)
   pgaudit.log_parameter = off        # Keep bind parameters off to avoid logging secrets/PII!
   pgaudit.log_catalog = off
   ```

---

## 6. GDPR & Right-to-Erasure Interaction

Audit logs must retain **accountability** (*"User `u_123` deleted invoice `inv_456` on `2026-01-12`"*) without holding **erasable PII** forever:
- Store **opaque pseudonymous IDs** (`actor_id = uuid`, `entity_id = uuid`) rather than embedding `email`, `full_name`, or `phone` inside `audit.events`.
- When a user is erased, scrub/crypto-shred their PII profile table while the immutable audit log remains legally compliant and intact.
- Ship `source_ip` and `user_agent` under shorter retention or hash/truncate after fraud window (e.g., 90 days) if required by EU DPO policy.
