# Context Loader: PHP Ecosystem (PHP 8.3+ / Laravel / Clean PHP)

> **Purpose:** Compact, high-signal AI context loader for PHP 8.3+/8.4+, Laravel 11/12, and clean PDO APIs/backends.  
> **Deep blueprint:** [../stack/php.md](../stack/php.md) | **Rules:** [security.md](../rules/security.md), [php.md](../rules/php.md), [api.md](../rules/api.md), [database.md](../rules/database.md), [testing.md](../rules/testing.md).

---

## Active Invariants (Always Enforce)

- **Strict PHP everywhere:** `declare(strict_types=1);` at top of every file, native param/return/property types, `readonly` classes/properties, backed `enum`s, PER-CS 2.0, PSR-4 autoloading.
- **SQL & Mass-Assignment Safety:** Prepared statements (`PDO::ATTR_EMULATE_PREPARES => false`) or bound Query Builder/Eloquent params only. Zero raw SQL interpolation. Explicit `$fillable` (never `$guarded = []`); always pass `$request->validated()` from `FormRequest`.
- **AuthZ & Multi-Tenancy:** Laravel Policies/Gates (`$this->authorize(...)`) + explicit tenant scope on every read/write/export. `404` masking for foreign-tenant IDs.
- **Money & Transactions:** `int` minor units or `brick/money` / `bcmath` (never PHP `float`). Wrap multi-step ledger/order writes in DB transactions; dispatch emails/webhooks via transactional outbox/queued jobs (`afterCommit`).
- **Crypto & Output:** `PASSWORD_ARGON2ID` / bcrypt >= 12, `hash_equals()` for HMAC/token checks, Blade `{{ $v }}` auto-escape (never `{!! $untrusted !!}`), `APP_DEBUG=false` & `display_errors=0` in prod.
- **Performance:** `Model::preventLazyLoading(!app()->isProduction())`, explicit eager loading (`with(...)`), cursor pagination on large tables.

---

## Pre-Finish Verification

```bash
composer validate --strict
vendor/bin/pint --test
vendor/bin/phpstan analyse --level=8
vendor/bin/pest
composer audit
```
