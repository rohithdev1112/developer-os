# Data Retention, GDPR & Privacy Engineering

> **Scope:** Automated retention lifecycles, GDPR Articles 15/17/20 (Access, Erasure, Portability), crypto-shredding, PII separation from immutable ledgers/backups, and legal holds.  
> **Core Tension:** Privacy laws mandate erasing personal data promptly (typically <= 30 days under GDPR). Tax/financial laws mandate retaining invoices and accounting ledgers for 7–10 years. Solve both cleanly at **schema design time**—not during an emergency ticket.

---

## 1. Classify Every Column & Table at Design Time

| Tier | Examples | Retention Default | Erasure Action |
|---|---|---|---|
| **Direct PII** | Email, phone, full name, home address, DOB, IP, avatar | Account lifetime + 30d grace | Erase / anonymize / crypto-shred |
| **Sensitive / Regulated PII** | SSN, tax ID, passport, health data, bank account | Strictly minimum required | **Column-level KMS envelope encryption** + CSFLE + hard purge |
| **Authentication Secrets** | Password hash, MFA secret, refresh tokens | Account lifetime | Hard delete immediately on revocation/erasure |
| **Immutable Financial / Legal** | Ledger postings, issued invoices, tax filings | 7–10 years (jurisdiction dependent) | **Decouple from mutable PII!** Retain financial rows; anonymize/redact linked non-statutory fields |
| **Operational / Telemetry Logs** | Request logs, webhook payloads, sessions | 7–90 days | Partition drop / TTL |
| **Behavioral Analytics** | Aggregated counts, anonymized funnel metrics | 24–36 months | Irreversibly anonymize (`user_id` stripped/unlinked) |

---

## 2. Schema Pattern: Decoupling PII from Immutable Financial Records

**Never** embed mutable personal contact details without isolation inside append-only ledger lines.

- Store user PII in `core.user_profiles` (`email`, `full_name`, `phone`, `address`).
- `ledger.journal_entries` stores only opaque `tenant_id`, `account_id`, `source_ref_id` — **zero raw PII**.
- `billing.invoices` **must** preserve the legal invoice snapshot required by tax law (buyer legal entity name, VAT/GST ID, invoice address for corporate invoices) under statutory retention. For consumer/individual accounts, mark statutory retention fields explicitly and purge marketing/contact PII (`phone`, `notes`, `ip_address`).

---

## 3. Three Erasure Strategies Compared

| Strategy | Best For | Backups / Immutable Logs Handling |
|---|---|---|
| **1. Hard Delete (`DELETE`)** | Sessions, tokens, drafts, marketing leads, child prefs | Re-apply deletion tombstone log if a backup is ever restored! |
| **2. Pseudonymization / In-Place Anonymization** | Users linked to orders/tickets/audit trails (preserves FK & rollup integrity!) | Replace `email` -> `'deleted-' || id || '@erased.invalid'`, `full_name` -> `'Deleted User'`, `phone` -> `NULL`, clear JSONB metadata |
| **3. Crypto-Shredding (Per-Subject DEK)** | **Immutable logs, event stores, WORM backups, regulated enterprise PII** | Encrypt subject PII with a unique Data Encryption Key (DEK) stored in `privacy.subject_keys` (wrapped by KMS KEK). On erasure, **destroy the DEK** -> ciphertext across **all logs and historical backups** becomes mathematically unrecoverable instantly! |

### Crypto-Shredding Key Table (PostgreSQL)
```sql
CREATE SCHEMA IF NOT EXISTS privacy;

CREATE TABLE privacy.subject_keys (
  tenant_id       UUID        NOT NULL,
  subject_id      UUID        NOT NULL,
  encrypted_dek   BYTEA       NOT NULL,   -- AES-256-GCM DEK wrapped by KMS KEK
  kms_key_version TEXT        NOT NULL,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  destroyed_at    TIMESTAMPTZ,
  CONSTRAINT pk_privacy_subject_keys PRIMARY KEY (tenant_id, subject_id)
);
-- Upon verified GDPR erasure:
-- UPDATE privacy.subject_keys SET encrypted_dek = '\x'::bytea, destroyed_at = now() ...
-- (or DELETE row + record non-PII erasure receipt!)
```
> **Caveat:** Crypto-shredding requires strict discipline—**never** leak plaintext PII into error logs, tracing spans, cache keys, or unencrypted indexes!

---

## 4. End-to-End GDPR Erasure Pipeline (Idempotent & Auditable)

1. **Authenticate & authorize** the DSAR request (prevent malicious account deletion!).
2. **Check Legal Holds & active obligations** (open chargebacks, active court hold, unpaid statutory invoice). Record exemptions cleanly.
3. **Revoke active access immediately:** invalidate sessions, refresh tokens, API keys, and Redis caches.
4. **Propagate erasure across EVERY datastore:**
   - Primary SQL tables (`core.users`, `core.user_profiles`, `crm.notes`, etc.).
   - Secondary search indexes (Elasticsearch / Meilisearch / Typesense / pgvector embeddings!).
   - Object storage (avatars, uploaded PDFs, CSV exports in S3/GCS).
   - Analytics/warehouse/CRM sinks via outbox event (`subject.erasure_requested`).
   - Third-party processors (Stripe customer email if permitted, email ESPs like Postmark/SendGrid, support tools).
5. **Write non-PII erasure receipt** (`privacy.erasure_requests`: `request_id`, `tenant_id`, `subject_hash` = HMAC-SHA256 with pepper, `completed_at`, `exemptions_json`) so you can prove compliance to regulators **and** re-apply erasures after any catastrophic backup restore!
6. **Complete within statutory SLA** (GDPR: **30 calendar days**).

---

## 5. Partition-Based Automated Retention (Zero Bloat)

For high-volume append-only tables (`audit.events`, `webhook_deliveries`, `telemetry.metrics`):
- Use **monthly RANGE partitions** on `created_at`.
- Retention cleanup becomes an instant metadata operation with **zero MVCC bloat or vacuum storm**:
  ```sql
  -- 1. Optional: archive partition to encrypted cold Parquet on S3 Object Lock
  -- 2. Detach concurrently (PG 14+: non-blocking!)
  ALTER TABLE telemetry.metrics DETACH PARTITION telemetry.metrics_y2025m01 CONCURRENTLY;
  -- 3. Drop detached partition
  DROP TABLE telemetry.metrics_y2025m01;
  ```
- For non-partitioned moderate tables, delete in bounded chunks (`LIMIT 1000`) ordered by PK, throttling on replica lag.

---

## 6. Data Portability (GDPR Article 20 Export)

- Export **only** the requesting subject/tenant's data (strict RLS + explicit column allowlist — **never** include internal hashes, fraud scores, or other users' names/messages!).
- Deliver as structured JSON/CSV in a **short-lived, signed, encrypted download URL** (expires in 24–72 hours), then auto-delete the export artifact via bucket lifecycle rule.
- Never generate massive synchronous exports on the web request thread—enqueue an async background job.

---

## 7. Data Residency & Non-Production Hygiene

- **Multi-region residency (EU/US/APAC):** Pin tenant databases/shards explicitly by region (`tenant_region` routing key) and isolate WAL/backup buckets in the same region (verify cross-region DR complies with SCC/adequacy laws).
- **Non-production environments:** **NEVER** copy raw production PII to dev, QA, staging, or local laptops. Use synthetic seed factories (Faker) or run deterministic anonymization pipelines in CI/staging before snapshot distribution.
