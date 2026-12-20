# PHP Stack Standard

> **Authority:** Inherits [base-contract.md](../../.ai/standards/base-contract.md), [Standards Index](../../.ai/standards/README.md), and [AGENTS.md](../../AGENTS.md).  
> **Scope:** Production PHP 8.3+ (8.4-compatible) APIs and services — both framework-agnostic Clean PHP (PSR-7/15/11/3/20) and Laravel modular monoliths.  
> **Canonical Refs:** [php-8-standards.md](../../.ai/php/php-8-standards.md) · [clean-php-oop.md](../../.ai/php/clean-php-oop.md) · [laravel-architecture.md](../../.ai/php/laravel-architecture.md) · [pdo-security.md](../../.ai/php/pdo-security.md) · [php.md (backend)](../../.ai/backend/php.md) · [php rule](../../.ai/rules/php.md) · [clean-php layout](../../.ai/standards/folder-structures/clean-php.md) · [laravel layout](../../.ai/standards/folder-structures/php-laravel.md)

---

## 1. Folder Structure

```text
php-service/
├── bin/
│   ├── console                         # CLI runner (migrations, maintenance, relay)
│   └── worker                          # Queue consumer with memory/signal guards
├── public/
│   └── index.php                       # Sole web front controller (zero app logic)
├── config/
│   ├── container.php                   # PSR-11 DI composition root
│   ├── env.php                         # Validated immutable EnvConfig readonly class
│   └── routes.php                      # HTTP route registration
├── src/
│   ├── Shared/
│   │   ├── Domain/                     # Value objects (Money, TenantId), ClockInterface
│   │   └── Infrastructure/             # PSR-15 ProblemDetails/RequestId, PDO, Monolog
│   └── Modules/
│       └── <Module>/
│           ├── PublicApi/              # Cross-module interfaces & readonly DTOs ONLY
│           ├── Domain/                 # Entities, ValueObjects, Backed Enums, Events
│           ├── Application/            # Ports, Commands/Queries & Handlers
│           ├── Infrastructure/         # PDO/Eloquent repositories, hydrators, gateways
│           └── Presentation/           # Thin PSR-15 Actions / Laravel Controllers
├── database/
│   └── migrations/                     # Reversible, non-blocking schema migrations
├── tests/
│   ├── Unit/                           # Pure domain & handler specs
│   ├── Integration/                    # Real PostgreSQL/MySQL container suites
│   └── Architecture/                   # deptrac layer-boundary config
├── composer.json                       # Strict PSR-4 autoload + audit/check scripts
├── composer.lock                       # Committed deterministic lockfile
├── phpstan.neon                        # level: max static analysis
└── php-cs-fixer.dist.php               # PER-CS 2.0 formatter contract
```

- Web server document root `MUST` point exclusively to `public/`; `src/`, `config/`, `database/`, and `.env` `MUST` sit outside the web root.
- For Laravel apps, keep domain modules under `app/Modules/<Module>/` following [php-laravel.md](../../.ai/standards/folder-structures/php-laravel.md) and forbid raw business logic inside Eloquent models or Blade templates.

---

## 2. Naming Convention

| Artifact | Convention | Example Pattern |
|---|---|---|
| Files & classes | PSR-4 `PascalCase` matching filename 1:1 | `IssueInvoiceHandler.php` |
| Namespaces | Root vendor/app prefix + bounded module | `App\Billing\Domain\Invoice` |
| Methods & variables | `camelCase` | `calculateSubtotal`, `$dueAt` |
| Typed class constants | `SCREAMING_SNAKE_CASE` with native type | `MAX_ALLOWED_ATTEMPTS` |
| Backed enum cases | `PascalCase` backed by lowercase snake string | `InvoiceStatus::PartiallyPaid` |
| Interfaces (ports) | Role noun (no `I` prefix or forced `Interface` noise) | `InvoiceRepository`, `ClockInterface` |
| Final DTOs / commands | Action/intent noun + suffix | `CreateInvoiceCommand`, `InvoiceResponse` |
| Tests | `<Subject>Test.php` mirroring `src/` namespace | `IssueInvoiceHandlerTest.php` |

- Every PHP file `MUST` use UTF-8 (no BOM), Unix LF endings, PER-CS 2.0 formatting, and `MUST NOT` include a closing PHP tag.

---

## 3. Architecture

- **Strict types everywhere:** Every source, test, migration, and CLI file `MUST` open with `declare(strict_types=1);` and declare explicit native types on every parameter, return, property, and class constant (no implicit nullables; PHP 8.4 ready).
- **Clean layer direction:** `Presentation -> Application -> Domain`; `Infrastructure` implements `Application\Port` interfaces. `deptrac` `MUST` block `Domain` from importing frameworks, PDO, Eloquent, or superglobals.
- **Immutability by default:** DTOs, commands, queries, events, value objects, and config objects `MUST` be `final readonly class`; timestamps `MUST` use UTC `DateTimeImmutable` via injected PSR-20 `ClockInterface`.
- **No associative-array contracts:** Untyped arrays `MUST NOT` cross application or domain boundaries; hydrate validated readonly DTOs at transport edges.
- **Concrete finality:** Concrete classes `SHOULD` be `final` unless explicitly designed as an extension contract.
- **Backed enums & exhaustive `match`:** Finite states `MUST` use backed enums paired with strict `match` (omitting `default` on closed enums so static analysis catches missing cases).
- **Explicit attributes:** Overridden methods `MUST` carry `#[Override]`; parameters carrying credentials/tokens/secrets `MUST` carry `#[SensitiveParameter]`.
- **Financial precision:** Monetary values `MUST` use integer minor units paired with ISO-4217 currency or fixed-precision decimal libraries (`brick/money` / `bcmath`), never `float`.
- **No superglobals in modules:** `$_GET`, `$_POST`, `$_SERVER`, `$_SESSION`, `$_COOKIE`, and `$_ENV` `MUST NOT` be read outside front-controller/bootstrap config.
- **Error discipline:** JSON encode/decode `MUST` throw on error (`JSON_THROW_ON_ERROR`); pre-check untrusted JSON syntax via `json_validate()` where helpful; `@` suppression and empty `catch` blocks are forbidden.

Cross-references: [static-analysis.md](../../.ai/php/static-analysis.md) · [composer-dependencies.md](../../.ai/php/composer-dependencies.md) · [queues-cron.md](../../.ai/php/queues-cron.md) · [deployment-fpm-nginx.md](../../.ai/php/deployment-fpm-nginx.md)

---

## 4. Security Rules

- Database access `MUST` use prepared statements with bound parameters exclusively; PDO `MUST` disable emulated prepares and enable exception error mode per [pdo-security.md](../../.ai/php/pdo-security.md) and [sql-injection.md](../../.ai/security/sql-injection.md).
- Passwords `MUST` use native Argon2id hashing, verification, and rehash checks; custom salts, MD5, SHA1, and raw SHA256 are forbidden.
- Tokens, webhook signatures, and secrets `MUST` be compared via timing-safe `hash_equals()` and generated exclusively via CSPRNG (`random_bytes` / `random_int`).
- `unserialize()` `MUST NOT` run on untrusted, client-supplied, or tamperable database input; use JSON plus strict DTO hydration.
- `eval()`, `extract()`, variable variables, dynamic properties, and shell functions (`exec`, `shell_exec`, `system`, `passthru`, backticks) with interpolated input are strictly forbidden.
- Strict comparisons (`===`, `!==`, `in_array` strict flag) `MUST` be used everywhere; `empty()` `MUST NOT` guard values where `'0'` or `0` is semantically valid.
- File uploads `MUST` validate MIME via server-side inspection (not extension/header), cap size, randomize storage names, and store outside `public/` per [uploads.md](../../.ai/security/uploads.md).
- `composer audit` `MUST` pass in CI with committed `composer.lock` and verified package provenance per [supply-chain.md](../../.ai/security/supply-chain.md).
- PHP runtime `MUST` run with `display_errors = Off`, `expose_php = Off`, `log_errors = On`, and strict session cookie flags (`Secure`, `HttpOnly`, `SameSite`).

Cross-references: [owasp-top10.md](../../.ai/security/owasp-top10.md) · [xss.md](../../.ai/security/xss.md) · [csrf.md](../../.ai/security/csrf.md) · [secrets.md](../../.ai/security/secrets.md)

---

## 5. Performance Rules

- Production PHP-FPM `MUST` enable OPcache with preloading (where beneficial), validated timestamps disabled on immutable deploys, and appropriately sized memory/interned strings per [performance.md](../../.ai/php/performance.md).
- Composer autoloader `MUST` be built with authoritative optimized classmap in production builds.
- PHP-FPM worker pools (`pm.max_children`, `pm.max_requests`) `MUST` be sized from measured RSS per worker to prevent host OOM thrashing and gradual memory leaks.
- Long-running CLI queue workers `MUST` enforce max job count, max memory threshold, graceful `SIGTERM` stop between jobs, and reconnect stale DB handles.
- Queries inside loops (N+1) `MUST` be eliminated via eager loading, joins, or batched `WHERE IN` fetches; large exports `MUST` stream via cursors/generators instead of hydrating full result sets into arrays.
- Expensive cross-request reads, rate limits, and idempotency keys `SHOULD` use Redis/APCu rather than local disk or repeated DB queries.
- Request timeouts and upstream HTTP client connect/read timeouts `MUST` be bounded so slow dependencies cannot starve all FPM workers.

Cross-references: [deployment-fpm-nginx.md](../../.ai/php/deployment-fpm-nginx.md) · [queues-cron.md](../../.ai/php/queues-cron.md) · [caching.md](../../.ai/backend/caching.md)

---

## 6. Testing Rules

- Domain entities, value objects, backed enums, and money calculations `MUST` have deterministic PHPUnit/Pest unit tests using an injected fake clock per [phpunit-pest.md](../../.ai/php/phpunit-pest.md).
- Repositories and migrations `MUST` run integration tests against real PostgreSQL/MySQL databases matching production engine/version.
- Static analysis gate `MUST` run PHPStan at max level (or Psalm equivalent), PER-CS 2.0 dry-run, `deptrac`, and `composer validate --strict` on every PR.
- Security tests `MUST` cover SQL injection resistance, CSRF/authz rejection, cross-tenant isolation, upload validation, and password/HMAC handling.
- Silent baselines or new inline ignore annotations `MUST` carry a linked ticket and rationale; never expand baselines silently.

Cross-references: [static-analysis.md](../../.ai/php/static-analysis.md) · [testing-standards.md](../../.ai/standards/testing-standards.md)

---

## 7. Code Review Checklist

- [ ] `declare(strict_types=1);` present at top; native types on all params, returns, properties, and constants; no closing PHP tag.
- [ ] DTOs/commands/VOs are `final readonly class`; no raw associative arrays crossing module boundaries.
- [ ] Zero `float` usage for currency, tax, FX, or ledger balances.
- [ ] `#[Override]` on overrides; `#[SensitiveParameter]` on password/token/secret parameters.
- [ ] PDO emulated prepares disabled; all SQL parameterized; zero dynamic table/column concatenation without allow-list.
- [ ] Strict comparisons, exhaustive `match` on backed enums, `JSON_THROW_ON_ERROR`, no `@` silencing, no empty `catch`.
- [ ] Zero superglobals accessed outside front controller/config; zero `unserialize`/`eval`/`extract`.
- [ ] `phpstan` (max), `php-cs-fixer`, `deptrac`, `composer audit`, and unit/integration tests pass.

---

## 8. Common Mistakes

| Mistake | Impact | Required Prevention |
|---|---|---|
| Omitting `declare(strict_types=1);` | Silent type coercion masks bugs and data corruption | Enforce via PHP-CS-Fixer and PHPStan rule |
| Leaving PDO emulated prepares enabled | Subtle SQLi edge cases and wrong int/float binding | Disable emulated prepares on every connection |
| Using `empty()` on optional numeric/string input | `'0'` and `0` treated as missing data | Compare explicitly against `null` and `''` |
| Passing untyped arrays through services | Hidden key typos and runtime failures | Hydrate typed `final readonly` DTOs at edges |
| Comparing HMACs/tokens with `===` | Timing side-channel exposure | Always compare via `hash_equals()` |
| Using `float` for money or `DateTime` (mutable) | Rounding drift and accidental state mutation | Integer minor units/`brick/money` + `DateTimeImmutable` |
| Unbounded FPM `pm.max_children` | Memory exhaustion kills PHP-FPM master under spike | Size pool strictly from measured worker RSS |

---

## 9. AI Instructions

1. `MUST` read `composer.json`, `phpstan.neon`, target module files, and `../../.ai/php/php-8-standards.md` before writing PHP code.
2. `MUST` emit PHP 8.3+/8.4-compatible strict code (`declare(strict_types=1);`, typed constants, `readonly` DTOs, `#[Override]`, `#[SensitiveParameter]`, backed enums, exhaustive `match`).
3. `MUST NOT` invent Composer packages, Laravel facades, config keys, or DB columns without checking the workspace and `composer.lock`.
4. `MUST` isolate all I/O and framework dependencies inside `Infrastructure/` and `Presentation/`; never leak superglobals or raw SQL into `Application/` or `Domain/`.
5. `MUST` enforce parameterized PDO/query-builder calls, tenant scoping, Argon2id, `hash_equals()`, and RFC 9457 error mapping on the first pass.
6. `MUST` run and report `phpstan`, formatter check, `deptrac`, `composer audit`, and PHPUnit/Pest test outcomes.

---

## 10. Production Checklist

- [ ] PHP 8.3+ / 8.4 container pinned; `display_errors = Off`, `expose_php = Off`, `log_errors = On`.
- [ ] OPcache configured for immutable production deploys with validated timestamps off and tuned memory.
- [ ] Composer installed with `--no-dev --classmap-authoritative` and verified clean via `composer audit`.
- [ ] PHP-FPM pool sizing verified against container memory limits with slowlog enabled.
- [ ] Document root restricted strictly to `public/`; secrets injected outside web root.
- [ ] Structured JSON logs (Monolog) redact credentials, tokens, cookies, and PII; correlation ID attached.
- [ ] Queue workers handle `SIGTERM`, cap memory/jobs, and auto-restart via supervisor/orchestrator.
- [ ] DB migrations tested reversible and zero-downtime compatible prior to rollout.
