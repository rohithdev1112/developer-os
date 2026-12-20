# PHP 8.3+ Project Starter Template

> **Template ID:** `php` · **Version:** `1.0.0` · **Module:** Module 5 (`project-templates`)  
> **Type:** Zero-source-code, reusable starter pack (documentation, blueprint, checklists, manifest, and env template only).  
> **Authority:** [AGENTS.md](../../AGENTS.md) · [Standards Index (Module 3)](../../.ai/standards/README.md) · [Stack Standards (Module 4)](../../stack-standards/README.md)

---

## 1. Overview

Production-ready starter pack for **PHP 8.3+** (8.4-compatible) APIs and backend services — supporting both **framework-agnostic Clean PHP** (PSR-4, PSR-7/PSR-15, PSR-11, PSR-3, PSR-20, PDO) and **modular Laravel 11+**. Enforces `declare(strict_types=1);`, immutable `final readonly class` DTOs/Value Objects, prepared statements only, Deptrac layer boundaries, PHPStan `level: max`, PER-CS 2.0 formatting, and hardened PHP-FPM + Nginx containers.

This pack contains **no application source code**. Copy its artifacts into a new repository to establish consistent architecture, security gates, naming conventions, git workflow, AI context, and launch checklists from day one.

### Primary Contents

| File | Purpose |
|---|---|
| [README.md](./README.md) | Template overview, stack matrix, quickstart, and governance links |
| [blueprint.md](./blueprint.md) | Folder structure, architecture, naming, git/branch strategy, initialization workflow, AI context skeleton |
| [checklists.md](./checklists.md) | Operational dependency, security, performance, testing, deployment, docs, and DoD checklists |
| [template.manifest.json](./template.manifest.json) | Machine-readable metadata for tooling, CI, Docker, standards, and skill tags |
| [.env.example](./.env.example) | Placeholder-only environment template (never commit a populated `.env`) |

---

## 2. Technology Stack

| Layer | Standard Choice | Baseline / Notes | Stack Standard |
|---|---|---|---|
| Runtime | PHP | `>= 8.3` (8.4-compatible), OPcache + PHP-FPM | [php.md](../../stack-standards/backend/php.md) |
| Web Server | Nginx | Sole document root `public/`; zero app files exposed | [nginx.conf](../../docker/nginx.conf) |
| Architecture | Clean PHP (PSR) / Laravel 11+ | Modular Clean Architecture; zero framework imports in `Domain/` | [clean-php.md](../../.ai/standards/folder-structures/clean-php.md) · [php-laravel.md](../../.ai/standards/folder-structures/php-laravel.md) |
| Database (Primary) | PostgreSQL or MySQL | PostgreSQL `16+` or MySQL `8.x` (InnoDB, `utf8mb4`), PDO bound params | [postgresql.md](../../stack-standards/database/postgresql.md) · [mysql.md](../../stack-standards/database/mysql.md) |
| Cache / Queues | Redis (optional) | `7+` for sessions, rate limits, cache, background workers | [redis.md](../../.ai/database/redis.md) |
| Static Analysis & Style | PHPStan + Deptrac + PHP-CS-Fixer / Pint | PHPStan `level: max` (level 8+ w/ Larastan), PER-CS 2.0 | [php.md](../../stack-standards/backend/php.md) |
| Testing | PHPUnit / Pest + Testcontainers | Unit + real DB integration + architecture boundary tests | [php-testing.md](../../.ai/testing/php-testing.md) |
| Package Manager | Composer | `composer validate --strict`, committed `composer.lock`, `composer audit` | [dependency-standards.md](../../.ai/standards/dependency-standards.md) |

---

## 3. Quickstart Commands

Run commands inside your target repository (never modify Developer OS directly).

1. **Copy starter files** — Copy `blueprint.md`, `checklists.md`, and `template.manifest.json` into `docs/project-template/`; copy `README.md` and `.env.example` to repository root.
2. **Create local environment file** — Copy `.env.example` to `.env` and fill local placeholder values (keep `.env` gitignored and outside `public/`).
3. **Sync AI agent contracts** — Run `../../scripts/sync-ai-config.ps1` (Windows) or `../../scripts/sync-ai-config.sh` (POSIX) pointing at the target repository.
4. **Install dependencies** — Run `composer install --prefer-dist --no-interaction` once `composer.json` and `composer.lock` are initialized.
5. **Start local stack** — Launch PHP-FPM, Nginx, database, and Redis via [docker-compose.php.yml](../../docker/docker-compose.php.yml) (plus [docker-compose.mysql.yml](../../docker/docker-compose.mysql.yml) or [docker-compose.postgres.yml](../../docker/docker-compose.postgres.yml)).
6. **Run quality gates** — Execute:

```text
composer validate --strict
composer audit
vendor/bin/php-cs-fixer fix --dry-run --diff
vendor/bin/phpstan analyse
vendor/bin/deptrac analyse
vendor/bin/phpunit
```

7. **Run secret scan before commit** — Execute `../../scripts/check-secrets.ps1` or `gitleaks detect --source . --redact`.

---

## 4. Environment Configuration Note

- Use [.env.example](./.env.example) as the sole committed environment contract.
- Every secret value MUST use placeholders (`CHANGE_ME`, `YOUR_*`, `REPLACE_WITH_*`, `example.com`).
- Load and validate environment variables once inside `config/env.php` into an immutable `readonly` config object — forbid direct `$_ENV` / `getenv()` access inside `src/Modules/` per [env-config-standards.md](../../.ai/standards/env-config-standards.md).
- Ensure `.env`, `config/`, `src/`, `vendor/`, and `database/` sit strictly **outside** the web server document root (`public/`).
- Store production secrets in a managed vault / secret manager, never in git or container images.

---

## 5. Governance, Security, Testing, Deployment & Docs

| Domain | Primary References |
|---|---|
| Agent Contract & Memory | [AGENTS.md](../../AGENTS.md) · [project-standards.md](../../.ai/memory/project-standards.md) · [forbidden-patterns.md](../../.ai/memory/forbidden-patterns.md) · [security-baseline.md](../../.ai/memory/security-baseline.md) |
| Module 3 Standards | [Standards Index](../../.ai/standards/README.md) · [base-contract.md](../../.ai/standards/base-contract.md) · [clean-php.md](../../.ai/standards/folder-structures/clean-php.md) · [php-laravel.md](../../.ai/standards/folder-structures/php-laravel.md) · [api-standards.md](../../.ai/standards/api-standards.md) · [error-standards.md](../../.ai/standards/error-standards.md) · [logging-standards.md](../../.ai/standards/logging-standards.md) |
| Security | [Security Index](../../.ai/security/README.md) · [owasp-top10.md](../../.ai/security/owasp-top10.md) · [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md) · [sql-injection.md](../../.ai/security/sql-injection.md) · [csrf.md](../../.ai/security/csrf.md) · [xss.md](../../.ai/security/xss.md) · [multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md) |
| Database | [mysql.md](../../.ai/database/mysql.md) · [postgresql.md](../../.ai/database/postgresql.md) · [migrations.md](../../.ai/database/migrations.md) · [redis.md](../../.ai/database/redis.md) |
| Testing | [Testing Index](../../.ai/testing/README.md) · [php-testing.md](../../.ai/testing/php-testing.md) · [unit-integration.md](../../.ai/testing/unit-integration.md) · [api-contract.md](../../.ai/testing/api-contract.md) |
| Performance | [Performance Index](../../.ai/performance/README.md) · [php-fpm.md](../../.ai/performance/php-fpm.md) · [database-tuning.md](../../.ai/performance/database-tuning.md) |
| Docker & CI/CD | [docker/README.md](../../docker/README.md) · [docker-compose.php.yml](../../docker/docker-compose.php.yml) · [php-fpm.Dockerfile](../../docker/php-fpm.Dockerfile) · [nginx.conf](../../docker/nginx.conf) · [dockerignore.php](../../docker/dockerignore.php) · [security-hardening.md](../../docker/security-hardening.md) · [ci-php.yml](../../.github/workflows/ci-php.yml) · [security-scan.yml](../../.github/workflows/security-scan.yml) |
| Deployment & Checklists | [deployment-standards.md](../../.ai/standards/deployment-standards.md) · [checklists/README.md](../../checklists/README.md) · [php-production.md](../../checklists/php-production.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md) · [database-migration.md](../../checklists/database-migration.md) · [Pack Checklists](./checklists.md) |
| External Skills Registry | [registry.json](../../.ai/skills/registry.json) · [routing-matrix.md](../../.ai/skills/routing-matrix.md) (reference only — never copy external skill repos) |
