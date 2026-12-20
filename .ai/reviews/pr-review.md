# Pull Request Review Rubric (Universal Gate)

> **Purpose:** Baseline cross-stack code review rubric executed on every PR before merge. Pair with stack/domain rubrics in this directory based on touched paths.  
> **Enforced by:** [../agents/reviewer.md](../agents/reviewer.md) and human code owners.

---

## 1. Severity Scale & Merge Policy

| Severity | Criteria | Merge Gate |
|---|---|---|
| `BLOCKER` | Exploitable security flaw, cross-tenant leak, data/money corruption, committed secret, irreversible prod migration, guaranteed crash/regression | **BLOCK** — mandatory fix + re-review |
| `HIGH` | Logic/race bug, missing authz or input validation on reachable path, severe N+1/OOM/timeout risk, breaking API change without version bump, missing required regression/tenant test | **BLOCK** — mandatory fix (or explicit time-boxed waiver) |
| `MEDIUM` | Boundary erosion, partial error handling, moderate perf drag, incomplete UI state/a11y, missing edge-case test | Fix in PR if small; else linked ticket |
| `LOW` | Localized readability, minor duplication, imprecise naming, minor doc drift | Optional; non-blocking |
| `NIT` | Pure preference not enforced by formatter/linter (max 3 per PR) | Non-blocking |

---

## 2. Rubric Matrix (Defect Patterns & Verification Checks)

### A. Scope, Diff Hygiene & Contracts
| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Secret, `.env`, private key, or production dump present in diff | Scan diff + `gitleaks detect`; confirm git history clean |
| `HIGH` | Breaking API/event/schema change without version bump or Expand-Contract plan | Compare OpenAPI/DTO/event schemas and migrations against callers |
| `HIGH` | Disabled CI gate, `--no-verify`, newly added `.skip`/`.only`, lowered coverage/PHPStan floor | Inspect CI YAML, test files, `tsconfig`, `phpstan.neon`, `eslint` disables |
| `MEDIUM` | Unrelated refactor, formatting churn, dead code, or accidental lockfile diff mixed with feature | Verify every hunk traces directly to the task description |
| `LOW` | Missing or misleading PR summary / missing linked ticket / stale inline comments | Confirm PR description states intent, risk, rollback, and verification |

### B. Correctness, Concurrency & Failure Modes
| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Floating-point math for money/tax/discounts or mutable posted ledger rows (`D1`–`D2`) | Verify `bigint` minor units / `NUMERIC` / `bcmath` and append-only reversals |
| `BLOCKER` | Unhandled null/undefined crash on primary path or silent data loss on partial write | Trace every branch, transaction boundary, and error return |
| `HIGH` | TOCTOU race condition on balance/inventory/status/uniqueness (check-then-insert without lock/unique constraint) | Confirm atomic conditional `UPDATE`, DB `UNIQUE` constraint, or optimistic `version` check |
| `HIGH` | Non-idempotent POST/payment/webhook handler lacking `Idempotency-Key` or dedup table | Replay duplicate request conceptually & verify test coverage |
| `HIGH` | External HTTP/email/queue call inside open DB transaction (`D4`) | Inspect transaction blocks; require transactional outbox + `afterCommit` |
| `HIGH` | Empty `catch {}`, swallowed exception, or returning `200 OK` on error (`Q1`–`Q2`) | Verify typed error mapping and RFC 9457 Problem Details response |
| `MEDIUM` | Missing timeout/AbortSignal, retry without backoff/jitter, or unbounded in-memory cache/array | Check all I/O calls and process-level caches for caps and TTLs |
| `LOW` | Off-by-one/timezone/DST/empty-collection assumption in non-critical helper | Trace `0`, `1`, `max`, UTC/DST boundaries |

### C. Security & Multi-Tenancy (Always Run)
| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Missing server-side authz or missing `tenantId` scope on read/update/delete/export (`S4`) | Confirm session + RBAC/ABAC + `tenantId` + ownership on every handler & query |
| `BLOCKER` | SQL/NoSQL/shell/template injection or raw `req.body` mass assignment (`S1`–`S3`, `S8`) | Verify parameterized queries, strict Zod/`FormRequest` allowlist, safe escaping |
| `BLOCKER` | Trusting client-supplied `role`, `tenantId`, `userId`, `price`, `tax`, or `total` (`S5`) | Confirm server derives identity from session & recomputes monetary values |
| `HIGH` | Missing rate limiting on auth/OTP/reset/expensive endpoints or missing webhook HMAC verification | Check middleware stack and raw-body HMAC + timestamp replay window |
| `HIGH` | Logging passwords, tokens, API keys, cookies, or unredacted PII | Inspect log statements and error serializer payloads |
| `MEDIUM` | Verbose internal error details leaking table names/field internals in `4xx`/`5xx` | Verify sanitized RFC 9457 `detail` + `traceId` |

### D. Type Safety, Maintainability & Observability
| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `HIGH` | `any`, unchecked `as Type` on external JSON, floating promises, or unvalidated `process.env` | Check strict TypeScript / PHP `declare(strict_types=1)` compliance |
| `MEDIUM` | Business logic leaked into HTTP controller, ORM hook, or React UI component | Trace layer direction (`Adapters → Application → Domain`) |
| `MEDIUM` | Missing structured log context (`traceId`, `tenantId`, event name) on state-changing failure | Confirm catch/error paths emit actionable structured telemetry |
| `LOW` | Deep nesting (>3 levels), oversized cohesive-less function, unclear naming | Evaluate readability and cognitive load |
| `NIT` | Minor phrasing/ordering improvement with zero runtime/clarity risk | Keep <= 3 per PR; omit if already lint-managed |

### E. Test Verification
| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Security/auth/tenant/billing change with zero executable tests proving denial/isolation | Require `401`, `403`, cross-tenant denial, and invariant tests |
| `HIGH` | Bug fix missing a regression test that fails prior to the fix | Confirm regression test directly reproduces reported root cause |
| `HIGH` | Repository/migration test mocks DB or uses SQLite instead of real PG/MySQL | Inspect test harness setup (Testcontainers / Docker DB service) |
| `MEDIUM` | Flaky patterns (`sleep`, `waitForTimeout`, real clock, unseeded random, network calls) | Search diff for timers, `Date.now()`, `Math.random()`, live URLs |
| `LOW` | Over-asserted mock call counts instead of observable state/output | Prefer output/state assertions |

---

## 3. Domain Rubric Routing

| Files Changed | Additional Required Rubric |
|---|---|
| Auth, crypto, JWT, uploads, webhooks, CORS, permissions, payments | [security-review.md](./security-review.md) |
| New module, cross-context contract, shared lib, queue/event flow | [architecture-review.md](./architecture-review.md) |
| Migrations, SQL, Prisma/TypeORM/Eloquent, indexes, RLS, Redis | [database-review.md](./database-review.md) |
| Hot endpoints, loops, batch jobs, bundle size, caching | [performance.md](./performance.md) |
| React, Next.js, Tailwind, forms, CSS, motion, HTML | [frontend-ui-review.md](./frontend-ui-review.md) |
| React Native, Expo, native configs, mobile nav | [react-native-review.md](./react-native-review.md) |
| PHP 8.3+, Laravel, Blade, PDO, Composer | [php-review.md](./php-review.md) |
| Three.js, React Three Fiber, GLSL, `.glb`/textures | [three-d-review.md](./three-d-review.md) |

---

## 4. Standard Review Output Format

1. **Verdict:** `APPROVE` | `REQUEST_CHANGES` | `BLOCK`
2. **Scope & Checks Run:** Files reviewed, rubrics applied, commands executed (and gaps).
3. **Findings:** Sorted strictly `BLOCKER` → `HIGH` → `MEDIUM` → `LOW` → `NIT`; each entry includes `file:line`, failure/exploit scenario, evidence, and exact fix.
4. **Test & Rollout Gaps:** Required tests, migration phase, or monitoring checks prior to merge/deploy.
