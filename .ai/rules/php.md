# Rule: Modern PHP Standards (PHP 8.3+ / Laravel / Clean PHP)

> **Scope:** PHP 8.3/8.4+ backends, Laravel 11/12 apps, APIs, workers, and PDO-based clean PHP services.  
> **Standards:** PER-CS 2.0 (PSR-12 successor), PSR-4 autoloading, PHPStan level 8+, OWASP Top 10.

---

## 1. Non-Negotiable Baseline (`MUST`)

- **`declare(strict_types=1);` at line 2 of EVERY PHP file** (no exceptions).
- **Full native typing:** Parameter types, return types, property types, `readonly` classes/properties, backed `enum`s for domain states. Avoid untyped `array` shapes — document with PHPDoc generics/shapes (`@param list<InvoiceLineDto> $lines`) for PHPStan.
- **PER-CS 2.0 formatting & PSR-4:** One class/interface/enum per file, namespace matching directory path exactly.
- **No mass assignment:** In Laravel, explicitly define `$fillable` (never `$guarded = []`) and always pass `$request->validated()` from a `FormRequest` — **never** `$request->all()`.
- **Prepared statements only:** Always use PDO prepared statements (`ATTR_EMULATE_PREPARES => false`, `ATTR_ERRMODE => ERRMODE_EXCEPTION`) or bound Eloquent/Query Builder values. Never interpolate variables into `DB::raw()`, `whereRaw()`, or SQL strings.
- **Authorization on every action:** Enforce Laravel Policies / Gates (`$this->authorize(...)`) + explicit tenant scope (`GlobalScope` or repository filter) on every read/write/export.
- **Passwords:** `password_hash($pw, PASSWORD_ARGON2ID)` / `Hash::make()` (bcrypt cost >= 12 or Argon2id). Verify with `password_verify()`. Compare tokens/HMACs with `hash_equals()`.
- **Escape output:** Blade `{{ $value }}` (auto-escaped). Never use `{!! $untrusted !!}` or `echo $_GET[...]`.

---

## 2. DO / DON'T Matrix

| Area | DO | DON'T |
|---|---|---|
| Money math | `int` minor units or `brick/money` / `bcmath` | PHP `float` arithmetic for totals/tax |
| Dynamic SQL sorting | Match against explicit `match` allowlist | `->orderBy($request->input('sort'))` |
| File includes / eval | PSR-4 Composer autoloading | `eval()`, `unserialize($userInput)`, dynamic `include` |
| Shell commands | `Symfony\Component\Process\Process` with array args | `shell_exec("cmd $input")`, backticks |
| Errors & prod config | `APP_DEBUG=false`, `display_errors=0`, structured JSON logs | Exposing stack traces / Whoops in prod |
| N+1 prevention | Eloquent eager loading (`with(...)`) + `Model::preventLazyLoading(!app()->isProduction())` | Accessing relations inside loops |
| Async/slow work | Dispatch queued jobs (Horizon/Redis) with `$tries`, `$backoff`, idempotency | Sending bulk emails/PDFs inside web requests |
| HTTP outbound | `Http::timeout(5)->retry(2, 200)` with SSRF URL validation | Unbounded `file_get_contents($userUrl)` |

---

## 3. Canonical PHP 8.3+ Handler Pattern

```php
<?php

declare(strict_types=1);

namespace App\Billing\Application;

use App\Billing\Domain\InvoiceId;
use App\Billing\Domain\InvoiceRepository;
use App\Billing\Domain\TenantId;
use App\Shared\Domain\NotFoundException;
use App\Shared\Domain\Clock;

final readonly class PostInvoiceHandler
{
    public function __construct(
        private InvoiceRepository $invoices,
        private Clock $clock,
    ) {}

    public function handle(TenantId $tenantId, InvoiceId $invoiceId): void
    {
        $invoice = $this->invoices->findForUpdate($tenantId, $invoiceId);
        if ($invoice === null) {
            throw new NotFoundException('Invoice not found.');
        }

        $invoice->post($this->clock->now());
        $this->invoices->save($invoice);
    }
}
```

---

## 4. Verification Gate
- `composer validate --strict`
- `vendor/bin/pint --test` (or `php-cs-fixer --dry-run`)
- `vendor/bin/phpstan analyse --level=8`
- `vendor/bin/pest` (or `phpunit`) covering auth, tenant isolation, validation, and concurrency paths
- `composer audit` clean of unmitigated high/critical advisories
