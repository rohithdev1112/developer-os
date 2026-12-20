# Folder Structure Blueprint: PHP Laravel (11+, Modular Clean Architecture)

> **Scope:** Enterprise Laravel 11+ (PHP 8.3+) modular monolith avoiding bloated `app/Models` + `app/Http/Controllers` spaghetti while retaining idiomatic Laravel tooling (Artisan, Queues, Policies, FormRequests, Eloquent inside infra adapters).

---

## 1. Canonical Directory Tree

```text
laravel-app/
├── app/
│   ├── Providers/
│   │   └── AppServiceProvider.php            # Container bindings for module Ports -> Adapters
│   ├── Shared/
│   │   ├── Kernel/                           # TenantId, Money (brick/money), ClockPort, DomainException
│   │   ├── Http/                             # RFC 9457 Problem Details exception renderer, RequestId middleware
│   │   └── Tenancy/                          # TenantContext resolver + RLS transaction wrapper
│   └── Modules/
│       └── Billing/
│           ├── BillingServiceProvider.php    # Registers module bindings, routes, migrations, listeners
│           ├── Domain/
│           │   ├── Entities/Invoice.php
│           │   ├── ValueObjects/InvoiceNumber.php
│           │   ├── Events/InvoiceIssued.php
│           │   └── Exceptions/InvoiceAlreadyIssuedException.php
│           ├── Application/
│           │   ├── Ports/InvoiceRepository.php
│           │   ├── Commands/
│           │   │   ├── IssueInvoiceCommand.php
│           │   │   └── IssueInvoiceHandler.php
│           │   ├── Queries/
│           │   │   └── GetInvoiceByIdHandler.php
│           │   └── DTOs/InvoiceData.php      # readonly DTOs (never pass Eloquent models out!)
│           ├── Infrastructure/
│           │   ├── Persistence/
│           │   │   ├── Models/InvoiceModel.php        # Eloquent model (internal to infra ONLY)
│           │   │   ├── Mappers/InvoiceMapper.php
│           │   │   └── EloquentInvoiceRepository.php
│           │   └── Listeners/
│           │       └── QueueInvoiceIssuedEmail.php    # ShouldQueue + idempotency guard
│           ├── Presentation/
│           │   ├── Http/
│           │   │   ├── Controllers/IssueInvoiceController.php  # Invokable single-action controller
│           │   │   ├── Requests/IssueInvoiceRequest.php        # FormRequest validation
│           │   │   ├── Resources/InvoiceResource.php           # Explicit API serialization
│           │   │   └── Policies/InvoicePolicy.php              # Server-side authz (RBAC + tenant)
│           │   └── routes.php
│           └── Database/
│               ├── Migrations/
│               └── Factories/
├── config/
├── tests/
│   ├── Unit/Modules/Billing/                 # Pure PHPUnit/Pest (zero DB/Laravel boot!)
│   ├── Feature/Modules/Billing/              # HTTP, authz, tenant isolation, DB RLS tests
│   └── Architecture/ArchTest.php             # Pest arch() / Deptrac enforcing layer boundaries
├── deptrac.yaml
├── phpstan.neon                              # Level 8+ with Larastan
└── composer.json
```

---

## 2. Laravel Production Rules

| Rule | Rationale |
|---|---|
| **`declare(strict_types=1);` in every file** | Eliminates implicit PHP type coercion bugs. |
| **Explicit `$fillable` allowlist (never `$guarded = []`)** | Prevents mass-assignment privilege escalation. |
| **Never leak Eloquent models to APIs/views directly** | Use `InvoiceData` DTOs + explicit `InvoiceResource` to prevent accidental exposure of hidden columns/PII. |
| **Single-Action Invokable Controllers** | Keep controllers thin: FormRequest -> Policy -> Command/Query Handler -> Resource. |
| **Prevent lazy loading & silent discards in dev/CI** | Call `Model::shouldBeStrict(!app()->isProduction());` in `AppServiceProvider` to catch N+1 and missing `$fillable` immediately. |
| **Queue Jobs: `ShouldBeUnique` / Idempotent** | Always pass IDs (never serialized full models if state can go stale) + `tenantId`; restore `TenantContext` at start of `handle()`. |
| **Money Arithmetic** | Use `brick/money` or integer minor units — **never PHP `float`**. |
| **Raw SQL Ban** | Never interpolate variables into `DB::raw()`, `whereRaw()`, or `orderByRaw()`. Always bind parameters and allowlist sort columns. |

---

## 3. Verification Checklist

- [ ] `deptrac` / Pest `arch()` confirms `Domain` imports zero `Illuminate\*` or `Eloquent` classes.
- [ ] `phpstan` (level 8+), `pint --test`, and `composer audit` pass in CI.
- [ ] Every mutating/private route enforces FormRequest validation + Policy authorization + tenant scope.
- [ ] `Model::shouldBeStrict()` enabled in non-production environments to eliminate N+1 loops.
- [ ] Production deploys run `php artisan config:cache`, `route:cache`, `event:cache`, and zero destructive migrations.
