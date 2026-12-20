# Zero-Downtime Deployment & Schema Evolution

> **Scope:** Release strategies, expand-contract database migrations, graceful shutdown/draining, Kubernetes probe correctness, and client/API skew safety.

---

## 1. Deployment Strategy Selection Matrix

| Strategy | Best For | Rollback Speed | Cost / Complexity | Key Requirement |
|---|---|---|---|---|
| **Atomic symlink switch** | Single/fleet VM PHP-FPM apps | Seconds (flip symlink) | Low | Immutable releases + OPcache reload |
| **Rolling update** | Stateless APIs/workers on K8s/ECS | Fast (1–3 min) | Low | Backward-compatible API + schema skew tolerance |
| **Blue / Green** | Major runtime/framework/OS upgrades, low-risk cutover | Instant (switch LB target) | High (2× transient capacity) | Both stacks share expand-phase DB cleanly |
| **Canary + automated analysis** | High-traffic critical APIs, payment/checkout flows | Instant (shift weight to 0%) | Medium–High | Automated error/latency/SLO comparison gates |

---

## 2. Expand-Contract Database Migrations (Zero-Downtime)

Code and schema **cannot** deploy atomically across multiple instances. Every schema change must tolerate `N` (old) and `N+1` (new) code running simultaneously against the same database.

### 4-Phase Protocol (Example: Renaming or Changing a Column)
1. **Expand (Release 1):** Add the new nullable column (`email_normalized TEXT NULL`) with **no** `NOT NULL` constraint or destructive drop. Set `lock_timeout` and `statement_timeout`.
2. **Dual-Write & Backfill (Release 2):** Deploy code that writes both old and new columns (reads still fall back to old if new is null). Run a throttled, resumable batch backfill job updating existing rows in small chunks (e.g., 1,000 rows/tx with brief sleeps) to avoid replication lag and table bloat.
3. **Switch Reads & Validate (Release 3):** Deploy code reading the new column. Add constraint safely (`CHECK (col IS NOT NULL) NOT VALID` → `VALIDATE CONSTRAINT` on PostgreSQL, which avoids long `ACCESS EXCLUSIVE` locks!).
4. **Contract (Release 4, after rollback window closes):** Stop writing old column, verify zero queries reference it via `pg_stat_statements`/slow logs, then drop the old column/index in a dedicated cleanup migration.

### High-Risk DDL Guardrails
- **PostgreSQL indexes:** Always use `CREATE INDEX CONCURRENTLY` (runs outside transaction block) and `DROP INDEX CONCURRENTLY`.
- **PostgreSQL timeouts on every migration:**
  ```sql
  SET lock_timeout = '3s';
  SET statement_timeout = '30s';
  ```
  If a migration cannot acquire a lock within 3s, abort cleanly instead of queueing behind a long read and piling up every web query behind it (classic lock-queue outage!).
- **MySQL/InnoDB:** Verify `ALGORITHM=INPLACE, LOCK=NONE` or use `gh-ost` / `pt-online-schema-change` on large hot tables (> millions of rows).
- **Defaults & backfills:** Avoid heavy table rewrites during deploy peak hours; verify migration runtime against a production-sized staging clone before shipping.

---

## 3. Graceful Shutdown & Connection Draining

Never kill running processes abruptly with `SIGKILL` during scale-in or rollout—causes dropped HTTP 502s, aborted DB transactions, and duplicated queue jobs.

Required shutdown sequence on `SIGTERM`:
1. Immediately mark readiness probe **unhealthy** (`503`) so the load balancer / kube-proxy stops routing **new** requests.
2. Sleep a brief propagation buffer (`preStop` hook, e.g., `5–10s` in K8s) because endpoints update asynchronously across nodes while `SIGTERM` fires immediately!
3. Stop accepting new keep-alive connections / stop polling new queue messages.
4. Finish all in-flight HTTP requests or current queue job cleanly within `terminationGracePeriodSeconds` (set ≥ max request/job timeout + 15s buffer).
5. Flush telemetry buffers (OpenTelemetry spans, metrics, buffered logs) and close DB/Redis connections cleanly.
6. Exit `0`.

---

## 4. Kubernetes Health Probe Semantics

| Probe | Purpose | What to Check | Never Check |
|---|---|---|---|
| **Startup** | Delays liveness/readiness until slow boot completes | App boot + compiled config loaded | External APIs |
| **Readiness** | Controls whether pod receives traffic | Local process ready + critical local dependency (DB pool check with short timeout) | Optional third-party APIs (Stripe/email outage shouldn't drain your entire fleet!) |
| **Liveness** | Triggers pod **restart** if process deadlocked | Lightweight event-loop/FPM ping only (`GET /health/live`) | Database/Redis/external services (causes cascading restart storms!) |

---

## 5. Frontend / Asset & API Skew Protection

- **Content-hashed static assets** (`app.8f9d2a1c.js`): retain old asset versions in CDN/object storage for at least 7–30 days after deploy so cached HTML tabs don't hit `404` during/after cutover.
- **Additive API evolution:** Never remove or change types of existing JSON fields in-place inside `/api/v1/`. Add new fields, deprecate old ones with sunset headers (`Deprecation`, `Sunset`), and introduce `/api/v2/` for breaking contracts.
- **Queue payload skew:** New jobs dispatched during rollout must remain readable by old workers until all old workers drain (and vice versa on rollback).

---

## 6. Post-Deploy Synthetic Verification Gate

Immediately after rollout (before declaring deploy complete):
1. Verify health endpoints across target instances (`200 OK`, expected `version`/`git_sha` header).
2. Run non-destructive authenticated smoke probes covering critical user journeys (read + synthetic canary write/rollback or dedicated canary tenant).
3. Watch SLO signals for 5–15 minutes: 5xx rate, P95/P99 latency, pod restarts, DB CPU/lock waits, queue depth/age, and PHP-FPM/worker saturation.
4. Trigger automated rollback on canary breach rather than waiting for human pager triage.
