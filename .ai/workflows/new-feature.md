# Workflow: New Feature Delivery

> **Purpose:** End-to-end executable playbook taking a feature from validated requirements to monitored production release without security, data, or contract regressions.  
> **Agents:** [architect.md](../agents/architect.md) → [database.md](../agents/database.md) / [backend.md](../agents/backend.md) / [frontend.md](../agents/frontend.md) / [mobile.md](../agents/mobile.md) → [qa-tester.md](../agents/qa-tester.md) → [reviewer.md](../agents/reviewer.md) / [security.md](../agents/security.md).

---

## Entry Criteria

- [ ] Clear problem statement, target user, measurable acceptance criteria, and non-goals (see [feature-request.md](../templates/feature-request.md)).
- [ ] Security/compliance scope identified (auth, multi-tenancy, PII, billing/PCI, external webhooks).
- [ ] No conflicting unresolved product rules (tax, permissions, retention, billing edge cases).

---

## Phase Flow

```mermaid
flowchart LR
  P1["1. Discover & Spec"] --> G1{"Spec Gate"}
  G1 --> P2["2. Schema & Contract"]
  P2 --> P3["3. Implement (Vertical Slice)"]
  P3 --> P4["4. Test & Harden"]
  P4 --> G2{"Review & Security Gate"}
  G2 --> P5["5. Docs & Flagged Rollout"]
```

---

## Phases & Decision Gates

### Phase 1 — Discover & Design Spec
1. Inspect existing modules, schemas, OpenAPI specs, design tokens, and adjacent tests.
2. For non-trivial changes (multi-file, new API/table, auth/billing, cross-module), write a concise [tech-spec.md](../templates/tech-spec.md) covering:
   - Domain invariants & legal state transitions.
   - API/event contract (RFC 9457 errors, cursor pagination, `Idempotency-Key`).
   - Authz matrix (role + ownership + `tenantId`).
   - Failure modes (timeout, duplicate submit, external outage, partial rollback).
   - Feature flag / kill switch & rollback path.
- **Decision Gate 1:** Human sign-off required if introducing new datastore/dependency, irreversible schema change, pricing/billing rule, or breaking API change.

### Phase 2 — Schema & Contracts First
1. Author Expand-Contract migration (if schema changes) per [db-migration.md](./db-migration.md).
2. Update OpenAPI 3.1 / Zod / event JSON Schema / PHP DTO contracts first so backend and frontend integrate cleanly without drift.
3. Verify schema constraints (`NOT NULL`, `UNIQUE`, `FK`, `CHECK`), indexes, and RLS policies.

### Phase 3 — Vertical-Slice Implementation
1. Implement from inside out: **Domain → Application Use Case → Persistence Adapter → Transport/Controller → UI/Mobile**.
2. Keep PRs small and reviewable (target `< 400` net lines per PR; stack PRs behind a feature flag for large initiatives).
3. Wire all 4 UI states (loading, empty, error, success), WCAG 2.2 AA accessibility, structured JSON logs (`traceId`, `tenantId`), and redacted error handling on the first pass.

### Phase 4 — Test & Security Hardening
1. Unit tests (domain invariants, boundary math, state machine).
2. Real-DB integration tests (constraints, transactions, outbox atomicity, concurrency/idempotency).
3. Mandatory negative authz & cross-tenant isolation tests (`401`, `403`, cross-tenant `404`).
4. E2E Playwright/Maestro for critical happy + failure-recovery path.
5. Run self-audit against [../security/owasp-checklist.md](../security/owasp-checklist.md) and [../memory/forbidden-patterns.md](../memory/forbidden-patterns.md).

### Phase 5 — Review, Docs & Rollout
1. Open PR using [pr-checklist.md](../templates/pr-checklist.md); route through [code-review.md](./code-review.md).
2. Update OpenAPI docs, changelog/release notes, and operational runbook/alerts if applicable.
3. Deploy behind feature flag → internal/canary → progressive rollout → monitor SLOs → remove dead flag after stability window.

---

## Verification Commands

```bash
# Node / TypeScript repo baseline (adapt to workspace scripts)
pnpm run lint
pnpm run format:check
pnpm exec tsc --noEmit
pnpm test
pnpm run build
pnpm run secrets:scan

# PHP / Laravel repo baseline
vendor/bin/pint --test
vendor/bin/phpstan analyse
composer audit
vendor/bin/pest --parallel
```

---

## Exit Criteria

- [ ] All CI gates green (lint, format, typecheck, unit/integration/contract/E2E, secret scan, build).
- [ ] Zero `BLOCKER` or unresolved `HIGH` review findings.
- [ ] Feature flag, metrics/alerts, rollback plan, and docs verified.
- [ ] Post-deploy smoke test confirms healthy 2xx/error rate/latency in staging/prod.
