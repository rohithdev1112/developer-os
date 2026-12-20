# Database Security Hardening Standards

> **Scope:** Access control, injection prevention, encryption (in transit & at rest), secret hygiene, network isolation, and OWASP/ASVS L2 database controls for PostgreSQL 16/17, MySQL 8.x, MongoDB 7+, and Redis 7+.  
> **Rule:** Assume the application server or a query parameter *will* be probed by an attacker. Layer independent controls at network, identity, engine, and schema levels.

---

## 1. Zero Injection Rules (All Engines)

| Engine | FORBIDDEN | REQUIRED |
|---|---|---|
| **PostgreSQL / MySQL** | String concatenation / template literals (`SELECT ... WHERE id = ${id}`) | Parameterized queries / prepared statements (`$1`, `?`). For dynamic **identifiers** (sort column, direction), validate strictly against a hardcoded **allowlist** (`const SORT_COLS = new Set(['created_at', 'total_minor'])`). |
| **MongoDB** | Passing raw `req.body` / `req.query` into `.find()`, `.updateOne()`, `.aggregate()`; `$where`, `$function`, `$accumulator` | Strict Zod/Valibot primitive validation; reject any key starting with `$` or containing `.`; set `javascriptEnabled: false`. |
| **Redis** | Interpolating unvalidated user strings into Lua scripts (`EVAL` string concat) or colon-separated keys | Pass dynamic values strictly via `KEYS[]` and `ARGV[]` arrays; sanitize/hash key segments (`sha256`). |
| **Bulk / `LIKE` / Regex** | Unescaped `%`, `_`, `\` or untrusted regex in `SIMILAR TO` / `~` / `$regex` (ReDoS!) | Escape `LIKE` wildcards or use safe full-text search; cap input length; enforce `statement_timeout` / `maxTimeMS`. |

---

## 2. Least-Privilege Identity & Role Matrix

Never share one superuser credential across services, CI, BI, and humans.

| Role | Privileges | Connection Path | Human Use? |
|---|---|---|---|
| `postgres` / `root` (superuser) | Emergency break-glass only; vaulted MFA rotation | Bastion/SSM only | Only in P1 incident |
| `app_migrator` | Schema owner (`CREATE`, `ALTER`, `DROP` on app schemas) | CI/CD deploy job (bypasses pooler) | No |
| `app_runtime` | `SELECT/INSERT/UPDATE/DELETE` on app tables; **`INSERT/SELECT` only** on `audit` & `ledger`; **`NOBYPASSRLS`** | PgBouncer / ProxySQL | No |
| `app_readonly` | `SELECT` only on approved views/tables (read replica!) | BI / analytics pool | No |
| `dba_support_ro` | Short-lived IAM/OIDC ticketed read-only role (mask PII views) | Teleport / Boundary / IAM Auth | Time-boxed (1–4h) |

### Hardening Details
- **Password hashing inside app:** Argon2id (preferred) or bcrypt (`cost >= 12`). **Never** MD5, SHA-1, bare SHA-256, or MySQL `PASSWORD()`.
- **DB auth:** Prefer **short-lived IAM/OIDC tokens** (AWS RDS IAM Auth, GCP Cloud SQL IAM) or Vault dynamic DB credentials with automatic TTL rotation. When static passwords are required, use `scram-sha-256` (PG), `caching_sha2_password` (MySQL 8.4), `SCRAM-SHA-256` (MongoDB), Redis ACL users.
- **PostgreSQL `pg_hba.conf`:** Reject `trust`, `password`, and `md5` methods; enforce `hostssl ... scram-sha-256`.
- **PostgreSQL `SECURITY DEFINER` functions:** Always set `SET search_path = pg_catalog, <target_schema>` and `REVOKE EXECUTE ... FROM PUBLIC; GRANT EXECUTE ... TO app_runtime;`.
- **Revoke dangerous extensions/primitives** from runtime roles (`COPY ... TO/FROM PROGRAM`, `pg_read_file`, MySQL `FILE` privilege, `local_infile = OFF`).

---

## 3. Network Isolation

- **Zero public database IPs** — place every database, replica, pooler, Redis, and MongoDB node in **private subnets with no internet route**.
- Security Groups / Firewall rules restrict ingress strictly to the specific application/pooler/bastion security groups on the exact port (`5432`, `6432`, `3306`, `27017`, `6379`).
- Restrict egress from database nodes (no outbound internet except approved backup/KMS endpoints).
- Use dedicated VPC endpoints (PrivateLink) for S3/KMS backup transfers.

---

## 4. Encryption in Transit & At Rest

### In Transit (TLS Mandatory)
- **PostgreSQL:** `ssl = on`, `ssl_min_protocol_version = 'TLSv1.3'` (or `TLSv1.2`), client URI **`sslmode=verify-full`** (never `disable` or blindly `require` without CA verification in prod!).
- **MySQL 8.x:** `require_secure_transport = ON`, `tls_version = TLSv1.2,TLSv1.3`, client verifies CA cert.
- **MongoDB 7+:** `net.tls.mode: requireTLS` + CA verification.
- **Redis 7+:** `port 0`, `tls-port 6379`, `rediss://` URI + client cert/mTLS where supported.

### At Rest
- Full disk/volume encryption (AWS KMS / GCP CMEK / LUKS AES-256) with annual key rotation **plus** client-side backup encryption with separate KMS key.
- **Column/Field-Level Envelope Encryption** (AES-256-GCM / AWS KMS / MongoDB CSFLE / Queryable Encryption) for highest-sensitivity fields:
  - Government IDs (SSN, EIN, passport)
  - Third-party OAuth tokens / webhook signing secrets stored in DB
  - MFA/TOTP seeds
  - Bank routing/account numbers
- Store **key version / `kek_id`** alongside every ciphertext so zero-downtime key rotation is possible!
- For deterministic exact lookup of encrypted fields (e.g., searching by encrypted email/SSN), store a separate **blind index**: `HMAC-SHA256(pepper_from_kms, normalized_value)`.

---

## 5. Secrets & Connection String Hygiene

- Load DB credentials exclusively from secret manager / env vars at runtime — **never** commit `.env`, `userlist.txt`, TLS private keys, or DSNs into git.
- **Never** log raw connection strings, query bind parameters containing PII/tokens, or full database error objects returned to HTTP clients.
- Map DB errors to sanitized RFC 9457 Problem Details payloads at the API boundary (never leak table names, column names, SQL fragments, or constraint internals to end users—log details server-side with `request_id`).

---

## 6. Resource Exhaustion / DoS Controls

- Enforce server-side timeouts on every DB role: `statement_timeout`, `lock_timeout`, `idle_in_transaction_session_timeout` (PG), `max_execution_time` (MySQL), `maxTimeMS` (MongoDB).
- Enforce maximum pagination `LIMIT` (e.g., max `100` items per API page) and cap JSONB/payload byte sizes at API validation layer.
- Rate-limit expensive search/export endpoints and route them to read replicas with isolated connection pools.
- Enable **query logging safeguards**: keep `log_statement = 'ddl'` (not `'all'`) and `pgaudit.log_parameter = off` to avoid persisting passwords or PII in centralized log pipelines.
