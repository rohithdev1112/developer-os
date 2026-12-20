# Memory: Project Standards

> **Purpose:** Durable cross-session baseline loaded on every engineering task. Captures non-negotiable standards that apply across `developer-os` and every project bootstrapped from it.  
> **Companion:** [../../AGENTS.md](../../AGENTS.md), [forbidden-patterns.md](./forbidden-patterns.md), [security-baseline.md](./security-baseline.md).

---

## 1. Engineering Standard

- **Target Bar:** Staff / Principal Engineer. Production-grade, maintainable, observable, and secure on the first pass.
- **Architecture:** Clean Architecture / Hexagonal (ports & adapters) + SOLID. Keep business logic free of framework, HTTP, ORM, and UI coupling.
- **Typing:** Full strictness across languages (TypeScript `strict` + `noUncheckedIndexedAccess` + `exactOptionalPropertyTypes`; PHP 8.3+ `declare(strict_types=1);` + PHPStan level 8+).
- **Security Posture:** OWASP Top 10, OWASP API Top 10 (2023), ASVS Level 2 by default. Zero "add security later."
- **API Style:** RESTful resource nouns under `/api/v1/`, OpenAPI 3.1 contract, RFC 9457 Problem Details error format, cursor pagination for large lists, idempotency keys on non-idempotent financial/order mutations.
- **Multi-Tenancy:** Every tenant-scoped SaaS table, query, cache key, queue message, and object-storage prefix must isolate by `tenantId` (plus PostgreSQL RLS defense-in-depth where applicable).
- **Financial Precision:** Integer minor units or fixed-precision `NUMERIC`/`DECIMAL` strictly. Double-entry immutable ledger for posted entries. Reversals instead of destructive edits.

---

## 2. Quality Gates (Definition of Done)

A change is **not done** until all applicable gates pass:

1. **Formatting & Linting:** `prettier`, `eslint`, `biome` (JS/TS), `pint` / `php-cs-fixer` (PHP).
2. **Type Safety & Static Analysis:** `tsc --noEmit` (zero errors), `phpstan analyse --level=8` (zero errors).
3. **Tests:** Unit + integration (real DB engine) + auth/tenant-isolation + regression test for bugs.
4. **Build:** Production build succeeds (`next build`, `tsc`, Docker multi-stage build, RN release bundle check).
5. **Security:** `gitleaks` clean, dependency audit triaged, input validation + server-side authz verified.
6. **Observability:** Structured JSON logs with `requestId`/`traceId`, PII/secrets redacted, explicit error classification.
7. **Diff Hygiene:** Minimal scoped diff, zero stray logs/comments/dead code, clean conventional commit.

---

## 3. Repository Runtime Floor

| Runtime / Tool | Baseline |
|---|---|
| Node.js | `>= 22.0.0` (LTS) |
| Package Manager | `pnpm >= 9.0.0` |
| TypeScript | `>= 5.7.2` |
| PHP | `>= 8.3` (strict types, readonly classes, backed enums) |
| PostgreSQL | `16` / `17` |
| MySQL | `8.x` (InnoDB, `utf8mb4`) |
| MongoDB | `7+` (replica set for transactions) |
| Redis | `7+` |
