# Task Decomposition Workflows (Vertical Slices)

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and [../../.ai/standards/base-contract.md](../../.ai/standards/base-contract.md).  
> **Scope:** Breaking complex ERP, CRM, Billing, SaaS, and Mobile epics into atomic, verifiable, independently mergeable vertical slices safe for AI execution across all context classes.  
> **Companion Specs:** [./multi-agent-collaboration.md](./multi-agent-collaboration.md) · [./context-loading-strategy.md](./context-loading-strategy.md) · [./prompt-chaining-workflows.md](./prompt-chaining-workflows.md)

---

## 1. Vertical Slice Principle

Never decompose by horizontal layer ("Build all 15 DB tables → then all 20 API routes → then all UI pages"). Horizontal batches break reviewability, blow up context windows, defer integration risk, and hide missing authz/tenant bugs until the end.

Decompose into **atomic vertical slices**: each slice cuts cleanly through Schema/Port → Domain/Use Case → API/Handler (with authz + validation + tenant scope) → Minimal UI/Client (if applicable) → Executable Tests, and leaves the repo **buildable, green, and revertible**.

---

## 2. Atomic Slice Sizing Invariants

| Attribute | Target Bound | Split Trigger |
|---|---|---|
| **Touched files** | 2–10 cohesive files (excluding auto-generated snapshots) | >12 files or >2 bounded modules → split |
| **Diff size** | ≤~400–600 logical lines | Larger diffs degrade both AI and human review recall |
| **Context fit** | Fits comfortably inside `M`/`L` Tier 2 budget ([./context-loading-strategy.md](./context-loading-strategy.md)) | Requires loading >2 unrelated domain specs → split |
| **Risk surface** | Single primary invariant (e.g., idempotency OR RLS OR state transition) | Combining migration + auth rewrite + UI redesign → split |
| **Verification** | Executable in one deterministic test command (<2 min local target) | Cannot write an automated pass/fail test → refine acceptance criteria |
| **Rollback** | Clean single-PR revert or Expand-Contract phase | Couples destructive DDL with app code → mandatory Expand-Contract split |

---

## 3. Domain-Specific Decomposition Blueprints

| Domain (Canonical Spec) | Recommended Vertical Slice Sequence |
|---|---|
| **Multi-Tenant SaaS** ([../../.ai/domains/saas-multi-tenant.md](../../.ai/domains/saas-multi-tenant.md) · [../../architecture/multi-tenant-saas.md](../../architecture/multi-tenant-saas.md)) | 1. Tenant table + PG RLS policy + isolation test → 2. Tenant resolution middleware + session claim binding → 3. RBAC/ABAC policy engine + denial tests → 4. First tenant-scoped resource CRUD + cross-tenant negative test → 5. Scoped cache/storage/queue prefixes → 6. Rate limits & audit log trail |
| **Billing & Double-Entry Ledger** ([../../.ai/domains/billing.md](../../.ai/domains/billing.md) · [../../architecture/billing-ledger-architecture.md](../../architecture/billing-ledger-architecture.md)) | 1. Chart of accounts + immutable journal/entry schema (`NUMERIC`/minor units, zero-sum `CHECK`/trigger) → 2. Pure double-entry posting service + balance invariant tests → 3. Idempotency key store + replay test → 4. Invoice lifecycle state machine (draft → issued → paid/void) + reversal entry → 5. Tax/discount deterministic calculator → 6. Webhook raw-HMAC handler + transactional outbox → 7. Reconciliation report query |
| **CRM** ([../../.ai/domains/crm.md](../../.ai/domains/crm.md) · [../../architecture/crm-architecture.md](../../architecture/crm-architecture.md)) | 1. Account/Contact schema + tenant RLS + CRUD → 2. Lead intake validation + dedup constraint → 3. Pipeline stages + allowed state transition guard → 4. Opportunity conversion transaction (atomic) → 5. Append-only activity timeline + cursor pagination → 6. Custom fields JSONB schema validation → 7. Search/filter indexes (`EXPLAIN ANALYZE`) + export authz |
| **ERP** ([../../.ai/domains/erp.md](../../.ai/domains/erp.md) · [../../architecture/erp-architecture.md](../../architecture/erp-architecture.md)) | 1. Product/SKU/Warehouse master data → 2. Append-only stock ledger (never mutable balance column alone) + concurrency lock test → 3. Purchase order workflow + approval gate → 4. Goods receipt posting to stock ledger (idempotent) → 5. Sales order reservation + allocation race test → 6. Fiscal period open/close guard → 7. Audit trail & variance reconciliation |
| **Offline-First Mobile** ([../../architecture/offline-first-mobile.md](../../architecture/offline-first-mobile.md)) | 1. Secure token storage + auth session lifecycle → 2. Local schema + repository adapter → 3. Read-only list screen (loading/empty/error/success + virtualization) → 4. Local mutation queue + idempotency client IDs → 5. Background delta sync + conflict resolution policy → 6. Retry/backoff UX + offline banner + logout wipe test |

---

## 4. Dependency DAG & Execution Order

Always order slices explicitly as a Directed Acyclic Graph (DAG):
1. **Wave 0 — Contracts & ADRs:** ADR approval (if irreversible), shared types/OpenAPI, Expand migration only.
2. **Wave 1 — Core Domain & Security Foundations:** Pure domain logic, DB constraints/RLS, negative security tests.
3. **Wave 2 — Parallel Feature Slices:** Disjoint vertical slices assigned via [./multi-agent-collaboration.md](./multi-agent-collaboration.md).
4. **Wave 3 — Integration, Observability & Hardening:** Outbox/webhooks, telemetry, perf `EXPLAIN ANALYZE`, Contract migration cleanup (separate deploy).

---

## 5. Slice Acceptance Contract (Definition of Ready & Done)

Every slice brief MUST declare:

```yaml
slice:
  id: "<EPIC-NN>"
  title: "<verb + single resource/behavior>"
  depends_on: ["<slice-id or none>"]
  risk_tier: "low | medium | high | critical"
  owned_paths: ["src/modules/<mod>/...", "tests/<mod>/..."]
  invariants:
    - "<authz / tenant / idempotency / money / state rule>"
  out_of_scope:
    - "<adjacent feature deferred to EPIC-NN+1>"
  acceptance_tests:
    - "<happy path + invalid input + unauthorized/cross-tenant + edge/concurrency>"
  rollback_plan: "<git revert | expand-contract phase | feature flag off>"
```

---

## 6. Verification Gate

- Every slice is independently compilable, testable, and revertible with zero stub handlers or TODO security checks.
- No slice combines destructive schema drops with behavioral changes (must split per Expand-Contract).
- Parallel slices in the same wave have strictly disjoint `owned_paths`.

---

## 7. Cross-References

- Domain specifications: [../../.ai/domains/saas-multi-tenant.md](../../.ai/domains/saas-multi-tenant.md) · [../../.ai/domains/billing.md](../../.ai/domains/billing.md) · [../../.ai/domains/crm.md](../../.ai/domains/crm.md) · [../../.ai/domains/erp.md](../../.ai/domains/erp.md)
- Reference architectures: [../../architecture/README.md](../../architecture/README.md)
- Feature workflow: [../../.ai/workflows/new-feature.md](../../.ai/workflows/new-feature.md)
- Migration workflow: [../../.ai/workflows/db-migration.md](../../.ai/workflows/db-migration.md)
- Agent selection by scope/risk: [./agent-selection-guide.md](./agent-selection-guide.md)
