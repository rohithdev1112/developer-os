# PHPUnit 11+ & Pest Testing Standards

> **Scope:** Production testing architecture, strict runner configuration, database parity, authorization/tenant matrices, architecture tests, and mutation testing for PHP 8.3+.

---

## 1. Testing Pyramid & Suite Taxonomy

| Suite | Purpose | Database / I/O | Target Share | Budget |
|---|---|---|---|---|
| **Unit** (`tests/Unit`) | Pure domain logic, Value Objects, Aggregate invariants, pricing/tax math, state transitions | None (in-memory fakes, deterministic `ClockInterface`) | ~60% | < 10 ms/test |
| **Integration** (`tests/Integration`) | PDO/Eloquent repositories, migrations, transactions, Redis locks, queue handlers | Real production DB engine (PostgreSQL / MySQL) + Redis container | ~25% | < 150 ms/test |
| **Feature / API** (`tests/Feature`) | Full HTTP request → auth → tenant scope → validation → action → JSON contract + RFC 9457 errors | Real DB, faked external HTTP (`Http::fake()` / mock PSR-18) | ~12% | < 300 ms/test |
| **Architecture** (`tests/Arch`) | Namespace dependencies, `strict_types`, forbidden globals/functions (`dd`, `dump`, `eval`) | Static AST/reflection | ~3% | < 3 s total |

Never mock the system under test or mock Eloquent query builders—test repositories against the real database engine.

---

## 2. Strict `phpunit.xml` Baseline

Enforce strict hygiene so silent warnings, deprecations, and risky tests fail CI immediately:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<phpunit
    xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
    xsi:noNamespaceSchemaLocation="vendor/phpunit/phpunit/phpunit.xsd"
    bootstrap="vendor/autoload.php"
    executionOrder="random"
    resolveDependencies="true"
    beStrictAboutOutputDuringTests="true"
    beStrictAboutChangesToGlobalState="true"
    failOnWarning="true"
    failOnRisky="true"
    failOnNotice="true"
    failOnDeprecation="true"
    failOnEmptyTestSuite="true"
    requireCoverageMetadata="false"
    cacheDirectory="var/cache/phpunit"
>
    <testsuites>
        <testsuite name="unit"><directory>tests/Unit</directory></testsuite>
        <testsuite name="integration"><directory>tests/Integration</directory></testsuite>
        <testsuite name="feature"><directory>tests/Feature</directory></testsuite>
        <testsuite name="arch"><directory>tests/Arch</directory></testsuite>
    </testsuites>
    <source>
        <include>
            <directory>app</directory>
            <directory>src</directory>
        </include>
    </source>
</phpunit>
```

`executionOrder="random"` catches order-dependent tests leaking global/static/DB state immediately.

---

## 3. Database Parity & Parallel Execution

- **Production engine parity:** Never run PostgreSQL or MySQL tests against SQLite in-memory. SQLite differs fundamentally in locking, JSON operators, partial indexes, foreign-key enforcement, strict typing, `DECIMAL` math, `ILIKE`, and transaction isolation.
- **Per-test isolation:** Prefer transaction rollback per test (`DatabaseTransactions` / explicit `beginTransaction` + `rollBack`). Use schema migrate-and-truncate only when testing multi-connection locks, `SAVEPOINT`-incompatible DDL, or `afterCommit` side effects.
- **Parallel runs:** Run suites in parallel with Pest `--parallel` / ParaTest using isolated databases/schemas per worker (`TEST_TOKEN` suffix, e.g., `app_test_1`, `app_test_2`) and matching Redis DB/key prefixes.
- **Zero network access:** Configure HTTP client fakes in `TestCase::setUp()` to throw on any unstubbed outbound HTTP call (`Http::preventStrayRequests()` in Laravel; strict mock PSR-18 client in clean PHP).

---

## 4. Mandatory Security & Authorization Test Matrix

Every private endpoint, repository query, and mutating action **must** cover:
1. **Unauthenticated (`401`):** Missing/expired/invalid credentials rejected.
2. **Wrong role / missing permission (`403`):** Authenticated user in the same tenant without capability rejected.
3. **Cross-tenant BOLA/IDOR (`404` or `403`):** User in Tenant A accessing/mutating Tenant B's resource ID rejected and DB state verified unchanged.
4. **Mass-assignment & privilege tamper:** Request injecting `tenant_id`, `role`, `price`, `status`, `is_admin` ignored or rejected (`422`).
5. **Validation & boundary cases:** Empty strings, max length + 1, negative amounts, currency mismatches, malformed UUIDs, SQL/HTML payloads.
6. **Idempotency & concurrency:** Replaying identical `Idempotency-Key` returns original result without duplicating rows, ledger entries, or charges.

```php
it('prevents cross-tenant invoice retrieval', function (): void {
    $tenantA = TenantFactory::create();
    $tenantB = TenantFactory::create();
    $invoiceB = InvoiceFactory::for($tenantB)->create();

    $this->actingAs($tenantA->admin())
        ->getJson("/api/v1/invoices/{$invoiceB->id}")
        ->assertNotFound();
});
```

---

## 5. Pest Architecture Tests

Codify invariants that survive refactors:

```php
arch('all source files use strict types')
    ->expect('App')
    ->toUseStrictTypes();

arch('debug helpers are forbidden')
    ->expect(['dd', 'dump', 'var_dump', 'print_r', 'ray', 'eval', 'unserialize'])
    ->not->toBeUsed();

arch('domain layer stays pure')
    ->expect('App\Modules\*\Domain')
    ->not->toUse([
        'Illuminate\Http',
        'Illuminate\Support\Facades\Auth',
        'Illuminate\Support\Facades\Request',
    ]);

arch('value objects and DTOs are readonly')
    ->expect('App\Modules\*\Application\Dto')
    ->toBeFinal()
    ->toBeReadonly();
```

---

## 6. Deterministic Test Data & Edge Cases

- Inject a frozen `ClockInterface` (e.g., `2026-01-15T12:00:00Z`)—never `sleep()` or assert wall-clock timestamps within loose tolerances. Test DST transitions, leap days (`2024-02-29`), and month-end billing boundaries explicitly.
- Keep factories minimal and valid by default; express test intent via explicit states (`->overdue()`, `->voided()`, `->inCurrency(Currency::EUR)`).
- Test financial calculations with exact integer minor units and rounding edge cases (split `$10.00` across 3 lines → verify sum equals exactly `1000`, never `999` or `1001`).

---

## 7. Coverage & Mutation Testing

- Generate coverage with PCOV (preferred, fast) rather than Xdebug.
- Enforce pragmatic thresholds: **≥ 90%** line/branch coverage on `Domain/` and financial/auth modules; never chase 100% on boilerplate DTO getters.
- Run **Infection** (`infection/infection`) against critical domain modules (billing, tax, ledger, authorization policies) in nightly/pre-release CI with minimum MSI (Mutation Score Indicator) **≥ 80%** to catch weak assertions that inflate coverage without verifying behavior.
