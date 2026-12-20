# PHP Engineering Standards (`.ai/php/`)

> **Authority:** Canonical PHP engineering specification for Developer OS repositories.
> **Baseline Runtime:** PHP 8.3+ (8.4-ready). PHP < 8.2 is unsupported and out of security maintenance.
> **Precedence:** Follows `AGENTS.md` and `.ai/security/` rules. Where any framework convenience conflicts with security or data integrity, security wins.

---

## 1. Navigation Map

| File | Scope | Load When |
|---|---|---|
| [php-8-standards.md](./php-8-standards.md) | Strict types, PER-CS 2.0 / PSR-12, readonly DTOs, enums, attributes, forbidden legacy patterns | Writing or reviewing any PHP code |
| [laravel-architecture.md](./laravel-architecture.md) | Modular monolith boundaries, strict Eloquent, FormRequests, Actions, Policies, tenant scoping | Working in Laravel 11+ codebases |
| [clean-php-oop.md](./clean-php-oop.md) | Framework-agnostic Clean/Hexagonal OOP, PSR contracts, Value Objects, Aggregate Roots, RFC 9457 | Building core libraries, Slim/Symfony/custom PHP, or domain layers |
| [pdo-security.md](./pdo-security.md) | Hardened PDO configuration, parameterization, dynamic identifier allow-listing, deadlock retries, cursors | Writing raw SQL, repositories, query builders, or DB adapters |
| [composer-dependencies.md](./composer-dependencies.md) | `composer.json` hardening, lockfile discipline, `composer audit`, SBOM, `allow-plugins`, platform pinning | Adding, updating, or auditing dependencies |
| [static-analysis.md](./static-analysis.md) | PHPStan max + strict-rules, Psalm level 1 + taint analysis, Rector, Deptrac, baseline ratcheting | Configuring CI gates, refactoring, or typing complex arrays |
| [phpunit-pest.md](./phpunit-pest.md) | Testing pyramid, Pest/PHPUnit 11+, parallel DB isolation, BOLA/tenant matrices, Infection mutation | Writing or fixing tests |
| [queues-cron.md](./queues-cron.md) | Async workers, idempotency, transactional outbox, backoff/DLQ, `SIGTERM` shutdown, cron locking | Building jobs, webhooks, schedulers, or CLI daemons |
| [deployment-fpm-nginx.md](./deployment-fpm-nginx.md) | Atomic releases, PHP-FPM pool sizing math, Nginx FastCGI hardening, systemd sandboxing | Provisioning or debugging runtime deployment |
| [performance.md](./performance.md) | OPcache, preloading, JIT trade-offs, N+1 elimination, stampede-safe caching, profiling | Optimizing throughput, latency, or memory |

---

## 2. Non-Negotiable PHP Gates

Every PR touching PHP code must satisfy all of the following before merge:

1. **Strict typing everywhere:** `declare(strict_types=1);` at line 2 of every PHP file; native parameter, property, return, and class constant types; zero implicit coercions.
2. **Formatting:** PER-CS 2.0 compliant (superseding PSR-12 for PHP 8.x syntax), enforced automatically via PHP-CS-Fixer or Laravel Pint in CI.
3. **Static analysis & security taint:** PHPStan level 9+ (or `max` with `phpstan-strict-rules` and `bleedingEdge.neon`) and Psalm taint analysis passing with zero new errors; baselines are frozen and only shrink.
4. **Input & boundary validation:** Validate all HTTP input, CLI args, webhook payloads, queue messages, and environment variables at entry boundaries into immutable, typed DTOs before domain logic runs.
5. **Database safety:** Parameterized queries / bound statements only (`PDO::ATTR_EMULATE_PREPARES => false`). Zero string interpolation for values; strict allow-lists for dynamic identifiers (`ORDER BY`, columns, tables).
6. **Financial precision:** Monetary values, tax rates, discounts, and ledger quantities use integer minor units (`int` cents/paisa with explicit currency code) or `bcmath` / `brick/money`—never `float`.
7. **Authorization & tenant isolation:** Enforce RBAC/ABAC, tenant scoping, and object ownership on the server for every mutation and private read—in HTTP handlers, queue workers, and CLI commands alike.
8. **Supply chain hygiene:** `composer.lock` committed, `composer audit --locked` clean, `allow-plugins` explicitly enumerated, `secure-http: true`, no unreviewed VCS forks.
9. **Production runtime hardening:** `expose_php = Off`, `display_errors = Off`, `log_errors = On`, `opcache.validate_timestamps = 0` in production, non-root FPM user, restricted `open_basedir` / systemd sandbox.
10. **Empirical verification:** All targeted unit, integration, authorization, and regression tests pass against the production database engine (PostgreSQL/MySQL), not SQLite substitutes.

---

## 3. Cross-Domain References

- Universal contract & precedence: `AGENTS.md`
- Security & OWASP checklists: `.ai/security/owasp-top10.md`, `.ai/security/owasp-api-top10.md`
- Database schema & indexing: `.ai/database/schema-design.md`, `.ai/database/postgresql.md`, `.ai/database/mysql.md`
- CI/CD, observability, hardening & DR: `.ai/devops/README.md`, `.ai/devops/cicd-pipelines.md`, `.ai/devops/linux-nginx-hardening.md`, `.ai/devops/observability-otel.md`

---

## 4. AI Agent Execution Protocol for PHP Tasks

1. Inspect `composer.json`, `composer.lock` (PHP version constraint, installed packages), `phpstan.neon*`, `psalm.xml*`, `phpunit.xml*`, and `.php-cs-fixer.*` / `pint.json` before editing.
2. Match the repository's existing architectural style (Laravel modular monolith vs. framework-agnostic Hexagonal/DDD) unless explicitly asked to refactor boundaries.
3. Run the repo's exact verification sequence after edits:
   ```bash
   composer validate --strict
   vendor/bin/pint --test           # or vendor/bin/php-cs-fixer fix --dry-run --diff
   vendor/bin/phpstan analyse --memory-limit=1G
   vendor/bin/pest                  # or vendor/bin/phpunit
   composer audit --locked
   ```
4. Never suppress PHPStan/Psalm findings with `@phpstan-ignore-line` or broad baseline regeneration to silence new bugs. Fix the type or invariant at the source.
