# Modern PHP 8.3+ & Laravel Production Backend Standard

> **Scope:** Clean, strictly typed PHP 8.3+/8.4 backend engineering (Laravel 11+ and framework-agnostic clean PHP / Slim / PSR standards).  
> **Companion Specs:** [api-design.md](./api-design.md) · [error-handling.md](./error-handling.md) · [auth.md](./auth.md) · [database-integration.md](./database-integration.md)

---

## 1. Strict Language & Tooling Baseline

- **Every PHP file starts with `<?php declare(strict_types=1);`** (no exceptions).
- Follow **PER-CS 2.0** (successor to PSR-12) enforced by `php-cs-fixer` or Laravel Pint.
- **Native types everywhere:** typed constructor property promotion, `readonly` classes/DTOs, union/intersection types, backed `enum`s for states/currencies, explicit return types (`void`, `never`, `array<string, mixed>` via PHPDoc generics).
- **Static analysis gate in CI:** PHPStan **Level 8+** (or Psalm level 2+) with zero ignored baseline creep.
- **Forbidden PHP constructs:** `eval()`, `extract()`, `unserialize()` on untrusted input, `shell_exec`/`exec`/`system` with interpolated strings, `md5()`/`sha1()` for passwords, `@` error suppression operator, dynamic variable variables (`$$var`).

---

## 2. Clean Action / Service & Readonly DTO Pattern

Keep Laravel Controllers thin — validate via `FormRequest`, authorize via `Policy`, construct a typed `readonly` DTO, delegate to a single-responsibility `Action`/`Service`, return an `API Resource` DTO.

```php
<?php

declare(strict_types=1);

namespace App\Invoices\Actions;

use App\Invoices\DTOs\IssueInvoiceCommand;
use App\Invoices\DTOs\InvoiceData;
use App\Invoices\Enums\InvoiceStatus;
use App\Invoices\Exceptions\InvoiceConflictException;
use App\Shared\Auth\TenantContext;
use App\Shared\Outbox\OutboxWriter;
use DateTimeImmutable;
use Illuminate\Support\Facades\DB;

final readonly class IssueInvoiceAction
{
    public function __construct(
        private OutboxWriter $outbox,
    ) {}

    public function execute(TenantContext $ctx, IssueInvoiceCommand $cmd): InvoiceData
    {
        return DB::transaction(function () use ($ctx, $cmd): InvoiceData {
            // Transaction-local RLS context for PostgreSQL safety
            DB::statement("SELECT set_config('app.tenant_id', ?, true)", [$ctx->tenantId]);

            $invoice = DB::table('invoices')
                ->where('tenant_id', $ctx->tenantId)
                ->where('id', $cmd->invoiceId)
                ->lockForUpdate()
                ->first(['id', 'customer_id', 'status', 'currency', 'total_minor', 'version']);

            if ($invoice === null) {
                throw InvoiceConflictException::notFound();
            }
            if ((int) $invoice->version !== $cmd->expectedVersion) {
                throw InvoiceConflictException::versionMismatch((int) $invoice->version);
            }
            if (InvoiceStatus::from((string) $invoice->status) !== InvoiceStatus::Draft) {
                throw InvoiceConflictException::alreadyIssued();
            }

            $issuedAt = new DateTimeImmutable('now', new \DateTimeZone('UTC'));
            $seqRow = DB::selectOne(
                'INSERT INTO invoice_sequences (tenant_id, fiscal_year, next_val)
                 VALUES (?, ?, 1)
                 ON CONFLICT (tenant_id, fiscal_year)
                 DO UPDATE SET next_val = invoice_sequences.next_val + 1
                 RETURNING next_val',
                [$ctx->tenantId, (int) $issuedAt->format('Y')],
            );
            $number = sprintf('INV-%s-%06d', $issuedAt->format('Y'), (int) $seqRow->next_val);

            $updated = DB::update(
                'UPDATE invoices
                 SET invoice_number = ?, status = ?, issued_at = ?, version = version + 1, updated_at = NOW()
                 WHERE tenant_id = ? AND id = ? AND version = ?',
                [$number, InvoiceStatus::Issued->value, $issuedAt->format('c'), $ctx->tenantId, $cmd->invoiceId, $cmd->expectedVersion],
            );

            if ($updated !== 1) {
                throw InvoiceConflictException::versionMismatch((int) $invoice->version);
            }

            $this->outbox->enqueue(
                tenantId: $ctx->tenantId,
                eventType: 'invoice.issued.v1',
                aggregateType: 'invoice',
                aggregateId: $cmd->invoiceId,
                payload: [
                    'invoiceId' => $cmd->invoiceId,
                    'invoiceNumber' => $number,
                    'totalMinor' => (string) $invoice->total_minor,
                    'currency' => (string) $invoice->currency,
                ],
            );

            return new InvoiceData(
                id: (string) $invoice->id,
                number: $number,
                status: InvoiceStatus::Issued,
                currency: (string) $invoice->currency,
                totalMinor: (string) $invoice->total_minor,
                version: $cmd->expectedVersion + 1,
                issuedAt: $issuedAt,
            );
        }, attempts: 3);
    }
}
```

---

## 3. Database, Money & Security Hygiene (PDO & Eloquent)

- **Raw PDO:** Always disable emulated prepares (`PDO::ATTR_EMULATE_PREPARES => false`), set `PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION`, `PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC`. Use bound parameters exclusively.
- **Eloquent:** Disable mass-assignment risks — define explicit `$fillable` (never `$guarded = []`). Enable `Model::preventLazyLoading(!app()->isProduction())`, `Model::preventSilentlyDiscardingAttributes(!app()->isProduction())`, and `Model::preventAccessingMissingAttributes(!app()->isProduction())` in `AppServiceProvider`.
- **Financial math:** Use **BCMath** or `brick/money` (integer minor units). Never PHP `float` for money/tax.
- **Passwords:** `password_hash($password, PASSWORD_ARGON2ID, [...])` / `Hash::driver('argon2id')`.
- **RFC 9457 Exceptions:** Register global exception renderer returning `application/problem+json` with `requestId` and zero stack traces when `APP_DEBUG=false`.
- **Production `php.ini` / OPcache:** `expose_php = Off`, `display_errors = Off`, `log_errors = On`, `opcache.enable = 1`, `opcache.validate_timestamps = 0` (immutable container deploys), strict `upload_max_filesize` & `memory_limit`.

---

## 4. Composer & Runtime Operations

- Commit `composer.lock`; run `composer install --no-dev --optimize-autoloader --classmap-authoritative` in Docker build.
- Run `composer audit` in CI.
- **Queue workers:** Run Horizon / `queue:work --max-jobs=500 --max-time=3600` under Supervisor/systemd to prevent long-running PHP memory leaks; restart workers gracefully on deploy (`queue:restart`).
- **PHP-FPM sizing:** Explicitly calculate `pm.max_children = floor((RAM - OS_overhead) / avg_worker_rss)` so traffic bursts never trigger Linux OOM kills.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Eloquent N+1 silently kills API p99 | `Model::preventLazyLoading()` in dev/test + CI query-count assertions. |
| Mass assignment overwrites `tenant_id` / `is_admin` | Explicit `$fillable` + `FormRequest::validated()` allow-list + `preventSilentlyDiscardingAttributes()`. |
| `APP_DEBUG=true` leaks `.env` credentials | Boot-time CI/infra check enforcing `APP_DEBUG=false` in staging/prod. |
| Queue worker leaks memory over days | Bounded `--max-jobs` / `--max-time` recycling + `queue:restart` on deploy. |
| Float rounding drift in Laravel billing | Mandatory `brick/money` or `BIGINT` minor units everywhere. |
