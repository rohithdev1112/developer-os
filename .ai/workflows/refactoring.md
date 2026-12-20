# Workflow: Safe Refactoring

> **Purpose:** Improve architecture, readability, typing, or performance safely **without** changing observable behavior — verified continuously by characterization tests and small atomic commits.  
> **Companion:** [../templates/refactor-plan.md](../templates/refactor-plan.md) | [../architecture/refactoring-catalog.md](../architecture/refactoring-catalog.md).

---

## Entry Criteria

- [ ] Clear structural driver (e.g., unblock feature, eliminate confirmed bug class, remove circular dependency, improve testability, fix measured perf bottleneck) — **never** refactor purely for taste.
- [ ] Scope, invariants to preserve, and explicit non-goals defined in [refactor-plan.md](../templates/refactor-plan.md).
- [ ] Separate PR from feature/bug-fix behavior changes (unless tiny prep refactor in its own distinct commit).

---

## Phases & Decision Gates

### Phase 1 — Characterize Current Behavior First
1. Inspect all callers, tests, public exports, serialized JSON shapes, DB side effects, error codes, and log events.
2. If test coverage on the target area is thin, **write characterization tests first** locking in current observable inputs/outputs/errors before moving a single line.
3. **Decision Gate:** If refactoring discovers an actual bug or security flaw, **stop mixing it into the refactor** — log/fix it in a separate dedicated commit or PR (exception: immediate `BLOCKER` security issue escalated directly).

### Phase 2 — Plan Incremental Safe Steps
Break large rewrites into a sequence of small, reversible, always-green transformations:
- **Strangler Fig** for replacing legacy modules/services behind an adapter seam.
- **Branch by Abstraction** for swapping libraries/ORMs/queues with zero freeze.
- **Extract / Inline / Move** pure cohesive steps keeping public signatures compatible until callers migrate.
- Set explicit timebox and rollback points (revert single commit cleanly).

### Phase 3 — Execute Atomic Green Commits
1. Apply one structural step at a time.
2. Run targeted test suite + `tsc --noEmit` / `phpstan` after **every** step.
3. Never delete old paths until telemetry/search confirms zero remaining callers (including dynamic imports, queues, cron configs, webhooks, and external clients).

### Phase 4 — Verify Behavioral Equivalence & Clean Up
1. Compare public API/OpenAPI diff, error payloads, SQL query count (no accidental N+1 regression), and bundle size.
2. Remove dead compatibility shims/deprecated helpers once migration completes.
3. Run full CI gates and review via [code-review.md](./code-review.md).

---

## Verification Commands

```bash
pnpm exec tsc --noEmit
pnpm run lint
pnpm run format:check
pnpm test
pnpm run build
git diff --stat main...HEAD
```

---

## Exit Criteria

- [ ] All pre-existing + characterization tests pass **unchanged** (proving zero accidental behavior drift).
- [ ] Zero new warnings, suppressions (`any`, `@ts-ignore`), circular deps, or query regressions.
- [ ] Old dead code cleanly removed (no duplicate parallel implementations lingering without migration owner).
- [ ] PR is cleanly revertible without data migrations.
