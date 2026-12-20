# Stack Blueprint: Modern PHP (PHP 8.3+ / Laravel / Clean PHP)

> **Purpose:** End-to-end production architecture for maintainable, strongly typed PHP 8.3+/8.4+ APIs, SaaS apps, and ERP/CRM/Billing backends.  
> **Quick loader:** [../contexts/php.md](../contexts/php.md) | **Rules:** [../rules/php.md](../rules/php.md).

---

## 1. Modular Architecture Layout (Laravel or Clean PHP)

```text
app/
├── Modules/
│   └── Billing/
│       ├── Domain/               # Entities, ValueObjects (Money, InvoiceId), Enums, DomainEvents
│       ├── Application/          # Commands, Queries, Handlers, Port Interfaces
│       ├── Infrastructure/       # Eloquent/PDO Repositories, Gateway Adapters, Migrations
│       └── Presentation/         # Controllers, FormRequests, API Resources, Policies
├── Shared/
│   ├── Domain/                   # TenantId, Clock, DomainException
│   ├── Infrastructure/           # OutboxDispatcher, TenantContext, Monolog Redactor
│   └── Http/                     # RFC 9457 ProblemDetailsRenderer, CorrelationIdMiddleware
config/
database/migrations/
tests/
├── Unit/                         # Pure domain logic & money/tax tests
└── Feature/                      # Real PostgreSQL/MySQL HTTP, auth, tenant-isolation tests
```

---

## 2. Production Stack Decisions

| Layer | Standard Choice | Hard Constraint |
|---|---|---|
| Runtime | PHP 8.3/8.4-FPM (+ OPcache enabled, JIT optional) behind Nginx | `expose_php = Off`, `display_errors = Off`, `APP_DEBUG=false` |
| Static Quality | Composer strict + Pint (PER-CS 2.0) + PHPStan Level 8+ | Zero ignored PHPStan baseline growth in new code |
| Validation & DTOs | Laravel `FormRequest` (`$request->validated()`) / Spatie Data | Never pass `$request->all()` to models or services |
| Persistence | PostgreSQL 16+ or MySQL 8.x (InnoDB, `utf8mb4`) | `ATTR_EMULATE_PREPARES => false`, explicit `$fillable`, `preventLazyLoading` |
| Auth & Crypto | Sanctum / Passport / OIDC + `PASSWORD_ARGON2ID` | Policies on every action; `hash_equals()` for signatures |
| Queues & Scheduler | Redis + Laravel Horizon (or Symfony Messenger) | Supervisor-managed workers, `$tries`, exponential `$backoff`, `afterCommit` |
| Testing | Pest / PHPUnit against real DB engine | Never rely on SQLite when using PG/MySQL-specific SQL or JSON |

---

## 3. Clean PDO Example (Framework-Agnostic)

```php
<?php

declare(strict_types=1);

namespace App\Shared\Infrastructure;

use PDO;

final class PdoFactory
{
    public static function create(string $dsn, string $user, string $password): PDO
    {
        return new PDO($dsn, $user, $password, [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES => false,
            PDO::ATTR_STRINGIFY_FETCHES => false,
        ]);
    }
}
```

---

## 4. Operational Readiness Checklist
- [ ] `composer install --no-dev --optimize-autoloader --classmap-authoritative` in prod Docker build.
- [ ] Config/routes/views cached (`php artisan optimize`), secrets injected via env/vault.
- [ ] Queue workers restarted gracefully (`horizon:terminate` / `queue:restart`) on every deploy.
- [ ] `composer audit` clean and scheduled backups verified with restore drills.
