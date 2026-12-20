# Pull Request Readiness Checklist

> **Instructions:** Copy into PR description and check only items actually verified empirically. Leave unchecked + explain any `N/A` or deferred gap.  
> **Rubric:** [../reviews/pr-review.md](../reviews/pr-review.md).

---

## Summary
- **Ticket / Spec:** `<link>`
- **Type:** `feat` | `fix` | `refactor` | `perf` | `security` | `migration` | `docs` | `chore`
- **What & Why:** `<concise 2–4 sentence summary>`
- **Risk Level:** `LOW` | `MEDIUM` | `HIGH`
- **Breaking Change:** `NO` | `YES (explain version/migration plan)`
- **Rollback Plan:** `<revert commit | toggle flag X | redeploy previous SHA (schema backward-compatible)>`

---

## Verification Evidence (Exact Commands Run)
- [ ] Formatting & lint clean (`pnpm run format:check`, `pnpm run lint`, `pint --test`)
- [ ] Typecheck / static analysis clean (`tsc --noEmit`, `phpstan analyse`)
- [ ] Unit tests passed (`<command + counts>`)
- [ ] Integration tests passed against **real DB engine** (`<command + counts>`)
- [ ] E2E / visual / contract checks passed (if applicable)
- [ ] Production build succeeded (`<command>`)
- [ ] Secret scan clean (`gitleaks` / `pnpm run secrets:scan`)
- **Unverified / Skipped (with reason):** `<list or None>`

## Security & Multi-Tenancy
- [ ] All external inputs validated with strict allowlist schema (Zod / `FormRequest`).
- [ ] Server-side authn + RBAC/ABAC + ownership + `tenantId` scope enforced on every read/write/export/job.
- [ ] Zero raw SQL/NoSQL/shell/HTML interpolation; zero mass assignment; zero client-trusted identity or prices.
- [ ] Zero secrets/tokens in code, logs, `NEXT_PUBLIC_*`, `EXPO_PUBLIC_*`, or `localStorage`/`AsyncStorage`.
- [ ] External webhooks verify raw-body HMAC + timestamp replay; outbound URLs guarded against SSRF.
- [ ] Dependency audit triaged (`pnpm audit` / `composer audit`) for any lockfile changes.

## Database, Reliability & Performance *(If Applicable)*
- [ ] Migrations follow Expand-Contract (non-blocking index creation, `lock_timeout`, `NOT VALID` constraints, tested rollback).
- [ ] Money uses integer minor units / `NUMERIC` / `bcmath`; ledger entries immutable & balanced.
- [ ] Non-idempotent mutations enforce `Idempotency-Key`; external I/O occurs outside DB transactions (outbox/`afterCommit`).
- [ ] Queries indexed, bounded with max-capped cursor pagination, free of N+1 loops (`EXPLAIN ANALYZE` checked for hot queries).

## Frontend / Mobile / 3D *(If Applicable)*
- [ ] Loading, empty, error, and success states handled explicitly; forms prevent double submit & preserve input.
- [ ] WCAG 2.2 AA contrast, semantic HTML/roles, keyboard focus/Escape, and `prefers-reduced-motion` verified.
- [ ] Zero hydration warnings, zero `useEffect` data fetching, responsive `320px` → `1440px+`.
- [ ] Mobile: SecureStore/Keychain, `FlashList`, safe areas, keyboard avoidance, offline/retry, iOS/Android parity.
- [ ] 3D: `.dispose()` cleanup, zero `setState`/allocations in `useFrame`, `dpr={[1, 2]}`, ErrorBoundary + fallback.

## Hygiene
- [ ] Minimal scoped diff (no unrelated refactors, debug logs, dead code, or `--no-verify` bypasses).
- [ ] Docs / OpenAPI / `CHANGELOG.md` updated where behavior or contracts changed.
