# Test Portfolio & Testing Trophy Strategy

> **Purpose:** Allocate test effort where defects actually hide — optimizing for high confidence per minute of CI runtime rather than vanity unit-test coverage.

---

## 1. Pragmatic Testing Trophy Allocation

| Layer | Share | What Lives Here | Dependencies | Max Single-Test Time |
|---|---|---|---|---|
| **Static** | Foundation | `tsc --noEmit`, `eslint`/`biome`, `phpstan --level=8`, `gitleaks`, OpenAPI lint, dependency audit | Compilers/linters | Whole suite `< 30s` |
| **Unit** | ~35–40% | Pure domain entities, value objects, money/tax math, state machines, policy evaluators, parsers | None (frozen clock & seeded IDs) | `< 10ms` |
| **Integration** | ~35–40% | Use cases, DB repositories, migrations, RLS policies, queues, Redis locks, HTTP controllers | Real ephemeral DB/Redis (Testcontainers); MSW/WireMock for external SaaS only | `< 200ms` |
| **Contract** | ~10% | OpenAPI 3.1 response conformance, async event JSON Schema, adapter-vs-fake parity suites | Mock wire provider / schema validator | `< 150ms` |
| **E2E & Visual** | ~10% | Revenue/auth/compliance critical paths (signup, login, RBAC switch, checkout, invoice issue) | Full app stack (Playwright / Maestro) | `< 30s` per flow |
| **Non-Functional** | Scheduled / Pre-release | k6 load/spike/soak, DAST/ZAP, chaos/timeout resilience, restore drills | Isolated staging env | Minutes (off PR hot path) |

---

## 2. Decision Rule: Where Should This Test Live?

1. **Pure calculation, invariant, or state machine with zero I/O?** → **Unit test** (add property-based test for numeric/ledger laws).
2. **Touches SQL, constraints, indexes, transactions, RLS, Redis, queue serialization, HTTP validation, or RFC 9457 mapping?** → **Integration test** against the real engine.
3. **Cross-service HTTP payload or published webhook/event schema?** → **Contract test**.
4. **Spans browser navigation, cookies/CSRF, forms, client cache, accessibility, or multi-step user journey?** → **E2E Playwright / Maestro** (keep count lean — 10–30 high-value flows, not every field permutation).
5. **Can a cheaper layer already prove the edge case?** → Push combinatorial matrix down to Unit/Integration; keep E2E focused on wiring and real browser/device behavior.

---

## 3. Anti-Patterns to Reject

- **Ice-Cream Cone:** 80% slow brittle E2E tests covering basic validation permutations.
- **Mock-Soup Unit Tests:** Mocking Prisma/PDO/Redis inside use-case tests and asserting `toHaveBeenCalledWith(...)` — breaks on refactors and misses SQL/constraint bugs.
- **SQLite Substitution:** Testing Postgres RLS, `JSONB`, advisory locks, or MySQL collation rules on SQLite in-memory.
- **Coverage Gaming:** Testing getters, framework boilerplate, or generated OpenAPI types to hit `100%`.

---

## 4. CI Execution Budget & Flakiness Policy

| Pipeline Stage | Target Duration | Trigger |
|---|---|---|
| Static + Unit | `<= 2 min` | Every push & PR |
| Integration + Contract + Negative Auth | `<= 6 min` | Every PR |
| Sharded E2E + Visual (changed/critical) | `<= 8 min` | PR to `main` & merge queue |
| Full E2E + k6 Smoke + Container Scan | `<= 15 min` | Merge to `main` / pre-release |
| Load/Soak + DAST + DR Backup Restore | `30–90 min` | Nightly / weekly scheduled |

**Flakiness SLA:**
- Zero silent auto-retries masking persistent defects (max 1 retry strictly tagged with flake telemetry).
- Quarantine any test failing intermittently twice in 7 days behind a tracked ticket with owner and **48h fix or delete SLA**.
- Delete tests that no longer guard real behavior rather than leaving `.skip` cemeteries.
