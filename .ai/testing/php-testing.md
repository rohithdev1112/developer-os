# PHP 8.3+ & Laravel Testing (PHPUnit / Pest)

> **Purpose:** Fast, strict, real-DB testing strategy for clean PHP packages and Laravel 11+ multi-tenant SaaS applications using Pest / PHPUnit, PHPStan L8+, and Composer scripts.  
> **Companion:** [../php/phpunit-pest.md](../php/phpunit-pest.md) | [../php/static-analysis.md](../php/static-analysis.md).

---

## 1. Mandatory Quality Gate Order

```bash
vendor/bin/pint --test
vendor/bin/phpstan analyse --memory-limit=1G
composer audit
vendor/bin/pest --parallel
```

- Every test file opens with `declare(strict_types=1);`.
- Enable `Model::preventLazyLoading(! app()->isProduction())` in `AppServiceProvider` so N+1 queries fail feature tests immediately.
- Run database tests against the **real target engine** (PostgreSQL 16 or MySQL 8 via Docker/CI service) — never SQLite when using JSON operators, enums, partial indexes, locking (`SELECT ... FOR UPDATE`), or RLS.

---

## 2. Test Layers & Conventions

| Suite | Directory | Trait / Setup | Scope |
|---|---|---|---|
| **Unit** | `tests/Unit/` | Zero framework boot / zero DB | Value objects, money (`bcmath`/minor units), state transitions, pure services |
| **Feature / Integration** | `tests/Feature/` | `RefreshDatabase` (or `DatabaseTransactions`) | HTTP endpoints, FormRequest validation, Policies, Eloquent repos, migrations, API Resources |
| **Architecture** | `tests/Arch/` | Pest `arch()` rules | Layer boundaries, `declare(strict_types=1)`, no `dd()`/`dump()`/`var_dump()`/`env()` leaks |
| **Queue & Jobs** | `tests/Feature/Jobs/` | `Queue::fake()` for dispatch; direct `->handle()` for execution | `afterCommit`, tenant re-hydration, idempotency on retry, overlap locks |

---

## 3. Architecture Tests (Pest `arch()`)

```php
<?php

declare(strict_types=1);

arch('domain layer stays framework-free')
    ->expect('App\Domain')
    ->not->toUse(['Illuminate', 'Laravel', 'PDO']);

arch('no debug helpers left in source')
    ->expect(['dd', 'dump', 'ray', 'var_dump', 'print_r'])
    ->not->toBeUsed();

arch('strict types declared everywhere')
    ->expect('App')
    ->toUseStrictTypes();
```

---

## 4. Mandatory Multi-Tenant & Authz Feature Test Pattern

Every tenant-scoped controller/action tests all four access cases:
1. Unauthenticated request → `401 Unauthorized` (RFC 9457 Problem Details).
2. Wrong role within same tenant → `403 Forbidden`.
3. Valid Admin in **Tenant A** requesting/mutating **Tenant B** record ID → `404 Not Found` (or `403` per API policy) with **zero DB mutation**.
4. Valid authorized user in **Tenant A** → expected `2xx` + explicit `assertDatabaseHas` + API Resource exact-key check (no leaked hidden fields).

Also test mass-assignment rejection: send `['tenant_id' => $otherTenant->id, 'role' => 'superadmin', 'status' => 'paid']` and assert DB values remain unchanged.

---

## 5. External Services, Time & Randomness

- Use `Http::fake()` with `Http::preventStrayRequests()` in `TestCase::setUp()` — zero unintended outbound HTTP calls.
- Use `Mail::fake()`, `Notification::fake()`, `Event::fake()` selectively; assert **real** `DB::afterCommit` timing by testing rolled-back transactions dispatch zero jobs/mails.
- Freeze time via `CarbonImmutable::setTestNow(...)` / `$this->travelTo(...)` and restore in `tearDown`.
