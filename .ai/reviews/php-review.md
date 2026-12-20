# PHP 8.3+ & Laravel Review Rubric

> **Purpose:** Audit strict modern PHP, clean OOP packages, Laravel 11+ apps, PDO repositories, Blade views, and queue workers for security, static typing, performance, and reliability.  
> **Enforced by:** [../agents/php.md](../agents/php.md) and [../agents/reviewer.md](../agents/reviewer.md).

---

## 1. Security & Injection Defense

| Severity | Defect Pattern (OWASP / CWE) | Verification Check |
|---|---|---|
| `BLOCKER` | SQL injection via string concat in PDO, `DB::raw()`, `whereRaw()`, `orderByRaw()`, or `PDO::ATTR_EMULATE_PREPARES => true` (`CWE-89`) | Require prepared bound statements + strict identifier allowlist |
| `BLOCKER` | `unserialize()` on untrusted data, `eval()`, `extract($_POST)`, `$$var`, or dynamic `include`/`require` (`CWE-502`, `CWE-94`) | Require `json_decode(..., JSON_THROW_ON_ERROR)` and explicit typing |
| `BLOCKER` | Command injection (`shell_exec`, `exec`, `system`, `passthru` with interpolated input) (`CWE-78`) | Use Symfony Process array args with explicit timeout or native PHP API |
| `BLOCKER` | XSS via Blade `{!! $untrusted !!}` or raw `echo` without `htmlspecialchars(..., ENT_QUOTES \| ENT_SUBSTITUTE, 'UTF-8')` (`CWE-79`) | Require `{{ }}` escaping everywhere |
| `BLOCKER` | Mass assignment: `Model::create($request->all())`, `$guarded = []`, or unvalidated controller input (`CWE-915`) | Require `FormRequest` + `$request->validated()` + explicit `$fillable` |
| `BLOCKER` | Missing Policy/Gate authorization or missing `tenant_id` scope on controller/job/export (`CWE-639`, `CWE-862`) | Verify authz + tenant scope in HTTP AND queued job handlers |
| `BLOCKER` | Weak password hash (`md5`/`sha1`/`sha256`), non-constant-time token compare (`===`), or `rand()`/`mt_rand()` for secrets | Require `PASSWORD_ARGON2ID`, `hash_equals()`, `random_bytes()` |
| `HIGH` | Unsafe file upload (trusting client extension/MIME, saving under `public/`, no size cap) (`CWE-434`) | Verify `finfo` magic bytes, UUID filename, private disk |
| `HIGH` | `APP_DEBUG=true` risk, disabled CSRF middleware, or raw SQL/stack trace returned in API JSON | Confirm RFC 9457 sanitized errors & strict env config |

---

## 2. Strict Typing, Architecture & Correctness

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | PHP `float` arithmetic used for money, tax, discounts, or ledger balances (`D1`) | Require integer minor units or `bcmath` / `brick/money` |
| `HIGH` | Missing `declare(strict_types=1);`, missing native param/return/property types, or PHPStan L8+ errors/new baselines | Run `phpstan analyse --level=8` and verify zero errors on diff |
| `HIGH` | Dispatching queued jobs/emails/webhooks **inside** uncommitted `DB::transaction` (phantom read / rollback leak) | Require `DB::afterCommit` or `ShouldDispatchAfterCommit` / outbox |
| `HIGH` | Calling `env()` outside `config/*.php` (returns `null` once `config:cache` is active) | Replace with `config('section.key')` |
| `HIGH` | Returning Eloquent models directly instead of API Resources / readonly DTOs (leaks hidden/internal columns) | Verify explicit Resource/DTO serialization |
| `MEDIUM` | Fat controller containing business rules/SQL instead of Action/UseCase + FormRequest + Policy | Check layer boundaries |
| `MEDIUM` | Catching `\Throwable` silently without structured PSR-3 log or rethrow | Verify typed exceptions and correlation context |
| `LOW` | Magic strings for statuses/roles instead of PHP 8.1+ backed `enum` | Convert domain state/roles to backed enums |

---

## 3. Performance, Queues & Database Safety

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `HIGH` | N+1 lazy loading inside loops/Resources or unbounded `Model::all()` / `->get()` | Verify eager loading (`with()`), `Model::preventLazyLoading()`, cursor/chunk pagination |
| `HIGH` | Queue job/cron missing `timeout`, `tries`, `backoff`, `WithoutOverlapping`, or idempotency check | Inspect job class properties and duplicate-execution safety |
| `MEDIUM` | Missing `unique()` / DB constraint guarding duplicate concurrent inserts | Check migration DDL alongside app validation |
| `MEDIUM` | Composer dependency added without `composer audit` check or floating `*`/`dev-` constraint | Review `composer.json`/`composer.lock` diff |
| `LOW` | Debug leftovers (`dd()`, `dump()`, `var_dump()`, `ray()`) | Block merge if in prod path (upgrade to `HIGH` if leaking data) |
| `NIT` | Minor docblock clarity beyond native types | Non-blocking |

---

## 4. Required Verification Evidence

- [ ] `pint --test` (or `php-cs-fixer --dry-run`) clean.
- [ ] `phpstan analyse` (level 8+) zero new errors/baseline additions.
- [ ] `composer audit` clean (or CVEs explicitly triaged).
- [ ] `pest` / `phpunit` passes against real target DB (PG/MySQL), including auth/tenant-isolation/queue tests.
