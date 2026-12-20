# Testing Architecture & Quality Gates

> **Scope:** Canonical testing playbook across TypeScript/Node.js, React/Next.js, React Native, PHP 8.3+/Laravel, PostgreSQL/MySQL/MongoDB, API contracts, visual regression, load testing, and security testing.  
> **Companion:** [../standards/testing-standards.md](../standards/testing-standards.md) | **Owner:** [../agents/qa-tester.md](../agents/qa-tester.md).

---

## 1. Navigation Map

| Guide | Purpose | Primary Stack |
|---|---|---|
| [test-pyramid.md](./test-pyramid.md) | Testing Trophy allocation, CI stage gates, coverage targets, flakiness SLA | Cross-stack |
| [unit-integration.md](./unit-integration.md) | Pure domain unit tests + real-DB Testcontainers integration tests | Vitest / Jest |
| [e2e-playwright.md](./e2e-playwright.md) | Critical journey browser tests, auth storage reuse, trace/CI sharding | Playwright |
| [api-contract.md](./api-contract.md) | OpenAPI 3.1 schema validation, consumer/provider contracts, breaking-change diff | OpenAPI / Spectral / Prism / Schemathesis |
| [php-testing.md](./php-testing.md) | PHPUnit/Pest unit, feature, DB transaction, policy, and queue tests | PHP 8.3+ / Laravel |
| [react-native-testing.md](./react-native-testing.md) | RNTL component/hook tests + Maestro/Detox device E2E | React Native / Expo |
| [visual-regression.md](./visual-regression.md) | Deterministic screenshot diffing, font/motion freezing, masking rules | Playwright / Chromatic |
| [performance-load.md](./performance-load.md) | k6 smoke, load, stress, spike, and soak tests with SLO thresholds | k6 |
| [security-testing.md](./security-testing.md) | Negative authz, multi-tenant isolation, injection/DAST, webhook/SSRF verification | Cross-stack / ZAP / Burp |
| [test-data-factories.md](./test-data-factories.md) | Deterministic builders, seeded RNG, frozen clocks, tenant-isolated teardown | TypeScript / PHP |

---

## 2. Non-Negotiable Release Gates

1. **Zero mocked DBs for persistence/RLS/migration assertions.** Use real target engines (`postgres:16`, `mysql:8`, `mongo:7`, `redis:7`) via Testcontainers or CI service containers.
2. **Every bug fix ships a regression test** proven to fail before the fix and pass after.
3. **Every private endpoint/query ships negative auth tests:** unauthenticated (`401`), wrong role (`403`), and cross-tenant ID access (`403`/`404`).
4. **Zero flaky tolerances:** No `sleep()` / `waitForTimeout()`, no unseeded randomness, no external internet calls in unit/integration CI, zero unexplained `.skip`/`.only`.
5. **Fast feedback loop:** Pre-commit runs format/lint/typecheck; PR CI splits fast static+unit+integration from sharded E2E/security/contract gates; heavy load/soak/DAST run nightly or pre-release against staging.

---

## 3. Standard CI Test Pipeline Flow

```mermaid
flowchart LR
  Static["Static Analysis (tsc / eslint / phpstan / gitleaks)"] --> Unit["Unit Tests (< 30s)"]
  Unit --> Integration["Integration Tests (Testcontainers DB/Redis)"]
  Unit --> Contract["OpenAPI & Event Contract Checks"]
  Integration --> E2E["Playwright / Maestro Critical E2E"]
  Integration --> Sec["Negative Auth & Tenant Isolation Suite"]
  E2E --> Visual["Visual Regression (pinned browser/fonts)"]
  Sec --> Release["Staging k6 Load + DAST Gate"]
```

---

## 4. Minimum Meaningful Coverage Floors

| Layer / Domain | Branch Target | Required Extra Proof |
|---|---|---|
| Billing, double-entry ledger, tax, auth, RBAC, tenant isolation | `>= 90%` | Property-based invariants (e.g., `sum(debits) === sum(credits)`) |
| Domain entities & application use cases | `>= 80%` (`85%` line) | State-transition matrix + concurrency conflict test |
| HTTP / GraphQL / Server Action adapters | Critical + error paths | OpenAPI schema validation + RFC 9457 error payload test |
| UI components & mobile screens | All 4 states | Loading, empty, error, success + keyboard/a11y check |
