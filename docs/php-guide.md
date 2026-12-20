# PHP Engineering Guide (PHP 8.3+ / Laravel / Clean PHP)

Production standards for backend APIs and enterprise modules written in **PHP 8.3+** (both **Laravel** and framework-agnostic **Clean PHP**). Enforces **PER-CS 2.0 / PSR-12**, strict typing, static analysis, and zero-trust security.

---

## 1. Non-Negotiable PHP 8.3+ Defaults

- **`declare(strict_types=1);`** at the top of **every** PHP file.
- Native parameter types, return types, property types, `readonly` DTOs/classes, constructor property promotion, backed `enum`s, and `match` expressions.
- Follow **PER-CS 2.0** (evolution of PSR-12) enforced via PHP-CS-Fixer or Laravel Pint.
- Static analysis gate: **PHPStan level 8+** (with Larastan for Laravel) or **Psalm**. Zero suppressed baseline bloat for new code.

```php
<?php

declare(strict_types=1);

namespace App\Modules\Billing\Domain;

final readonly class Money
{
    public function __construct(
        public int $amountMinor,
        public string $currency,
    ) {
        if (strlen($currency) !== 3 || strtoupper($currency) !== $currency) {
            throw new \InvalidArgumentException('Currency must be uppercase ISO-4217 code.');
        }
    }

    public function add(self $other): self
    {
        if ($this->currency !== $other->currency) {
            throw new \DomainException('Cannot add money with mismatched currencies.');
        }

        return new self($this->amountMinor + $other->amountMinor, $this->currency);
    }
}
```

For division, FX rates, or arbitrary precision decimal tax math, use **`brick/math`** (`BigDecimal`)—never native `float`.

---

## 2. Database & PDO Security

- **PDO Configuration (Clean PHP):**
  - `PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION`
  - `PDO::ATTR_EMULATE_PREPARES => false` (native prepared statements)
  - `PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC`
- **Zero SQL Interpolation:** Never concatenate variables into `query()`, `DB::raw()`, `whereRaw()`, or `orderByRaw()`. Allowlist dynamic sort columns and directions explicitly via `match`.
- **Laravel Eloquent Hardening:**
  - Enable `Model::shouldBeStrict(!app()->isProduction())` in dev/staging to catch lazy-loading N+1 queries, silently discarded attributes, and missing columns.
  - Define explicit `$fillable` (never `$guarded = []`) and pass validated data from `FormRequest::validated()` only.
  - Wrap multi-step ledger/order mutations inside `DB::transaction()`.

---

## 3. Security Baseline for PHP Applications

- **Auth & Hashing:** `password_hash($pw, PASSWORD_ARGON2ID)` (Laravel `Hash::make` configured to `argon2id`). Always compare tokens/HMACs using `hash_equals()`.
- **Output Escaping:** Blade `{{ $value }}` escapes by default; ban `{!! $untrusted !!}`. In plain PHP use `htmlspecialchars($v, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8')`.
- **Authorization:** Enforce Policies / Gates (`$this->authorize('update', $invoice)`) and global tenant scopes on **every** controller action, API route, and queued job.
- **File Uploads:** Validate MIME by file signature (`finfo`), enforce size limits, generate random UUID filenames, store **outside** public webroot (or private S3 bucket), and never `include`/`require` user-controlled paths.
- **Forbidden Functions on Untrusted Input:** `eval`, `exec`, `shell_exec`, `system`, `passthru`, `unserialize` (use `json_decode(..., flags: JSON_THROW_ON_ERROR)`), `extract`.
- **Session Hardening:** `session.cookie_httponly=1`, `session.cookie_secure=1`, `session.cookie_samesite=Lax`, `session.use_strict_mode=1`, regenerate session ID on login/privilege change.

---

## 4. Composer, Testing & Static Analysis

- Commit `composer.lock`; run `composer audit` in CI; pin production constraints cleanly.
- Run **Pest** or **PHPUnit** covering unit domain invariants, DB integration with transactions/Testcontainers, and negative cross-tenant/authz HTTP tests.
- Recommended CI check pipeline:
  1. `composer validate --strict`
  2. `pint --test` (or `php-cs-fixer fix --dry-run --diff`)
  3. `phpstan analyse --memory-limit=1G`
  4. `composer audit`
  5. `pest` / `phpunit`

---

## 5. Production Runtime (PHP-FPM + Nginx)

- `display_errors = Off`, `log_errors = On`, `expose_php = Off`, `open_basedir` where appropriate.
- Enable **OPcache** (`opcache.enable=1`, `opcache.validate_timestamps=0` in immutable containers, tune memory/interned strings).
- Run `php artisan config:cache`, `route:cache`, `event:cache`, `view:cache` during deploy build; restart queue workers cleanly (`php artisan queue:restart`) after each release so stale code never stays resident.
- Size `pm.max_children` explicitly from `(available_ram - os_overhead) / avg_worker_rss`—never guess.

See [PHP Production Checklist](../checklists/php-production.md) and [PHP Standards](../.ai/php/README.md).
