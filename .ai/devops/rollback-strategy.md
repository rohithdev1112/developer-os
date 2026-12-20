# Rollback Strategy & Recovery Runbooks

> **Scope:** Decision framework and step-by-step rollback procedures for application artifacts, Kubernetes, atomic VM releases, CDN assets, queues, and databases.

---

## 1. Rollback vs. Roll-Forward Decision Matrix

| Scenario | Preferred Action | Target Time | Rationale |
|---|---|---|---|
| Bad app code, elevated 5xx/latency after deploy | **Rollback artifact immediately** | `< 2 min` | Stop customer impact first; debug calmly in staging |
| Risky feature bug behind flag | **Flip feature-flag kill switch** | `< 30 sec` | Zero deploy risk; isolates affected feature only |
| Minor visual typo, no error/SLO impact | **Roll forward** via expedited PR | `< 30 min` | Lower churn if fix is trivial and verified |
| Expand-phase schema migration deployed + bad app | **Rollback app only** (leave additive schema) | `< 2 min` | Old code ignores new nullable column safely |
| Destructive DB corruption or irreversible data bug | **Stop writes → assess PITR vs targeted data repair** | Case-by-case | `down()` migrations risk catastrophic data loss |
| Bad config/secret rotation | **Revert config/restore prior active key version** | `< 2 min` | Dual-key rotation ensures prior key stays valid |

Rule of thumb: **do not debug live outages while customers are burning error budget.** Mitigate via rollback or kill switch first, then investigate root cause.

---

## 2. Database Rollback Invariant

**Never blindly execute `migrate:rollback` / `down()` migrations in production.**
- Dropping a newly added column deletes any data written to it during the deploy window.
- Schema rollbacks take table locks and frequently fail mid-way after partial traffic.
- Because all schema changes follow **expand-contract**, rolling back the application artifact to version `N` works safely against the expanded schema of `N+1`.
- Write explicit **forward-fix migrations** for schema defects, or restore from Point-in-Time Recovery (PITR) into a separate recovery instance and reconcile missing rows if corruption occurred.

---

## 3. Concrete Rollback Runbooks

### 3.1 Atomic Symlink / PHP-FPM VM Fleet
1. Identify previous known-good release directory: `ls -1t /srv/app/releases`.
2. Flip symlink atomically back to previous release:
   ```bash
   ln -sfn /srv/app/releases/<PREV_RELEASE> /srv/app/current.tmp
   mv -Tf /srv/app/current.tmp /srv/app/current
   ```
3. Reload PHP-FPM and reset OPcache/realpath cache so workers drop new code immediately:
   ```bash
   systemctl reload php8.3-fpm
   ```
4. Signal queue workers to gracefully restart on previous release (`php artisan queue:restart` or `systemctl reload app-worker`).
5. Confirm live `version` endpoint returns `<PREV_SHA>` and error rate/latency return to baseline within 3–5 minutes.

### 3.2 Kubernetes / Container Rollout
1. Inspect rollout history:
   ```bash
   kubectl -n prod rollout history deployment/api
   ```
2. Undo to prior revision (or re-deploy exact previous immutable `@sha256:` digest via GitOps/ArgoCD—preferred so Git state matches cluster state!):
   ```bash
   kubectl -n prod rollout undo deployment/api
   kubectl -n prod rollout status deployment/api --timeout=180s
   ```
3. **Important for GitOps (ArgoCD/Flux):** Revert the commit in Git rather than leaving manual `rollout undo` drift that auto-sync will immediately overwrite back to the broken version!

### 3.3 Blue/Green or Canary Cutover
1. Shift load balancer / Ingress / service mesh weight immediately back to `100%` previous stable pool/revision.
2. Keep failed revision scaled down or isolated briefly (without public traffic) if logs/heap dumps are needed for forensics, then terminate.

### 3.4 Frontend / CDN Assets
1. Roll back HTML entry point / edge deployment alias to previous immutable release ID.
2. Keep previous hashed static asset objects (`*.<hash>.js/css`) present—never purge prior release objects immediately during rollback.
3. Invalidate only unhashed entry paths (`/`, `/index.html`, `/manifest.json`, `/sw.js`), never wildcard-purge massive static asset caches unnecessarily (prevents origin stampede).

---

## 4. Queue & Async Skew Recovery

If broken revision `N+1` enqueued incompatible or malformed jobs:
1. Pause consumption on the affected queue only (preserve incoming messages).
2. Roll back worker code to `N`.
3. Inspect a redacted sample of queued/DLQ messages produced during the incident window.
4. Decide: write a small idempotent compatibility patch/replay transform, or discard provably invalid duplicate test events with full audit logging.
5. Resume consumption gradually and monitor error rate + downstream saturation (prevent thundering herd on backlog drain!).

---

## 5. Post-Rollback Verification Checklist

- [ ] Active running version/digest confirmed across 100% of web nodes and workers.
- [ ] GitOps / deployment state matches running state (no drift that triggers accidental re-deploy of bad commit).
- [ ] Error rate, P95/P99 latency, and burn-rate alerts returning to baseline.
- [ ] Any bad writes or stuck idempotency/outbox rows from the incident window audited and reconciled.
- [ ] Incident channel updated with mitigation timestamp and next action (root-cause PR + regression test).
- [ ] Broken commit reverted on `main` (or release blocked) so the next unrelated deploy doesn't re-introduce the defect.
