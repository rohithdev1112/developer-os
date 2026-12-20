# PHP 8.3+ Operational Checklists

> **Template ID:** `php` · **Companion:** [blueprint.md](./blueprint.md) · [README.md](./README.md)  
> **Master Checklists:** [checklists/README.md](../../checklists/README.md) · [php-production.md](../../checklists/php-production.md) · [owasp-asvs.md](../../checklists/owasp-asvs.md) · [database-migration.md](../../checklists/database-migration.md)

Complete every applicable item before milestone gates and production launch. Mark `N/A` explicitly with rationale where a control does not apply.

---

## 1. Dependency Checklist

Aligned with [dependency-standards.md](../../.ai/standards/dependency-standards.md) and [supply-chain.md](../../.ai/security/supply-chain.md):

- [ ] PHP `>= 8.3` platform version and required extensions explicitly declared in `composer.json` (`require` + `config.platform`).
- [ ] `composer.lock` committed and CI installs deterministically with `composer install --prefer-dist --no-interaction`.
- [ ] `composer validate --strict` passes with zero schema or autoload warnings.
- [ ] `composer audit` passes with zero unresolved high/critical advisories (or documented temporary waiver with ticket/expiry).
- [ ] Production images built with `--no-dev --optimize-autoloader --classmap-authoritative`.
- [ ] Zero abandoned packages; production licenses audited against organization policy.
- [ ] Automated dependency update PRs configured (Renovate / Dependabot) with review gates.
- [ ] External AI skills referenced via [registry.json](../../.ai/skills/registry.json) — zero copied external skill repos.

---

## 2. Security Checklist

Aligned with [owasp-top10.md](../../.ai/security/owasp-top10.md), [owasp-api-top10.md](../../.ai/security/owasp-api-top10.md), [sql-injection.md](../../.ai/security/sql-injection.md), and [php-production.md](../../checklists/php-production.md):

- [ ] Nginx document root points exclusively to `public/`; access to `.env`, `.git`, `src/`, `config/`, `database/`, and `vendor/` is blocked.
- [ ] `display_errors = Off`, `log_errors = On`, `expose_php = Off`, `allow_url_include = Off`, and dangerous unused functions disabled in production `php.ini`.
- [ ] Every PHP file declares `declare(strict_types=1);` with native types; PHPStan (`level: max` / 8+) passes cleanly.
- [ ] Zero superglobals (`$_GET`, `$_POST`, `$_SERVER`, `$_SESSION`, `$_ENV`) inside `src/Modules/`.
- [ ] PDO configured with `ATTR_ERRMODE => ERRMODE_EXCEPTION` and `ATTR_EMULATE_PREPARES => false`; bound parameters used everywhere.
- [ ] `ORDER BY` and dynamic filter columns strictly allowlisted; zero string-interpolated SQL (`DB::raw`, `whereRaw`, `orderByRaw`).
- [ ] Server-side RBAC/ABAC authorization, ownership checks, and `tenant_id` scoping enforced on every private read and mutation.
- [ ] Laravel apps (if used): explicit `$fillable` allowlists (never `$guarded = []`), zero raw Eloquent models leaked in API responses.
- [ ] Passwords hashed with `PASSWORD_ARGON2ID`; session cookies use `HttpOnly`, `Secure`, `SameSite=Lax/Strict`; session ID regenerated on login.
- [ ] CSRF protection enforced on cookie-authenticated state-changing endpoints; `hash_equals()` used for HMAC/token checks.
- [ ] Zero `eval()`, untrusted `unserialize()`, shell interpolation, or path traversal in file downloads/uploads.
- [ ] Structured JSON logs (Monolog) redact passwords, tokens, cookies, API keys, and PII.
- [ ] RFC 9457 error handler never leaks stack traces, SQL errors, file paths, or PHP version details.
- [ ] Secret scan (`gitleaks` / `check-secrets.ps1`) and SAST pass with zero unresolved high/critical findings.

---

## 3. Performance Checklist

Aligned with [php-fpm.md](../../.ai/performance/php-fpm.md), [database-tuning.md](../../.ai/performance/database-tuning.md), and [caching-strategies.md](../../.ai/performance/caching-strategies.md):

- [ ] OPcache enabled in production (`opcache.enable=1`, `opcache.validate_timestamps=0` for immutable builds, tuned memory/interned strings).
- [ ] PHP-FPM pool (`pm`, `pm.max_children`, `pm.max_requests`, `request_terminate_timeout`) sized against container RAM and DB max connections.
- [ ] Composer autoloader optimized (`--optimize-autoloader --classmap-authoritative`) during image build.
- [ ] Every foreign key, `tenant_id` column, and high-cardinality filter/sort column indexed and verified with `EXPLAIN ANALYZE` / `EXPLAIN`.
- [ ] All list endpoints use bounded cursor pagination; zero N+1 query loops (Laravel `Model::shouldBeStrict()` enabled outside prod).
- [ ] Slow operations (PDF/XLSX generation, emails, webhooks, batch imports) offloaded to queue workers (`bin/worker`).
- [ ] Worker processes recycle cleanly via max-jobs/memory threshold to avoid leaks and handle `SIGTERM`/`SIGINT` gracefully.
- [ ] Response compression, immutable static asset cache headers, and Redis caching tuned (with tenant-prefixed cache keys).

---

## 4. Testing Checklist

Aligned with [testing-standards.md](../../.ai/standards/testing-standards.md), [php-testing.md](../../.ai/testing/php-testing.md), and [unit-integration.md](../../.ai/testing/unit-integration.md):

- [ ] Pure unit tests cover domain entities, value objects, backed enum transitions, money math, and edge cases without DB/framework boot.
- [ ] Application handler tests verify validation, idempotency, domain errors, and port interactions.
- [ ] Integration tests run repositories and migrations against real PostgreSQL or MySQL containers (not mocked PDO/Eloquent).
- [ ] Authorization and multi-tenant isolation tests confirm Tenant A / unauthorized roles cannot read or mutate Tenant B data.
- [ ] SQL injection, invalid input, oversized payload, and CSRF/HMAC signature verification tests pass.
- [ ] Deptrac (or Pest `arch()`) verifies `Domain/` has zero framework, HTTP, or persistence dependencies.
- [ ] OpenAPI 3.1 contract tests verify response DTO shapes and RFC 9457 error responses.
- [ ] Every resolved bug includes a deterministic regression test.

---

## 5. Deployment Checklist

Aligned with [deployment-standards.md](../../.ai/standards/deployment-standards.md), [docker-standards.md](../../.ai/standards/docker-standards.md), [security-hardening.md](../../docker/security-hardening.md), and [pre-release.md](../../checklists/pre-release.md):

- [ ] Multi-stage [php-fpm.Dockerfile](../../docker/php-fpm.Dockerfile) runs as non-root user with minimal runtime extensions and pinned base image tag/digest.
- [ ] `.dockerignore` excludes `.env`, `.git`, `tests/`, local logs, and dev artifacts ([dockerignore.php](../../docker/dockerignore.php)).
- [ ] Nginx reverse proxy config ([nginx.conf](../../docker/nginx.conf)) enforces TLS headers, request size caps, fastcgi timeouts, and blocks dotfile/source access.
- [ ] Database migrations follow reversible expand-contract pattern and are tested against staging-scale data.
- [ ] Least-privilege DB user configured with TLS in transit; automated backups and restore drill verified with RTO/RPO documented.
- [ ] For Laravel deployments: `config:cache`, `route:cache`, and `event:cache` run cleanly during release build.
- [ ] `/healthz` and `/readyz` probes wired; queue workers gracefully finish in-flight jobs on `SIGTERM` before restart.
- [ ] Secrets injected from vault / secret manager at runtime (zero secrets baked into image layers).
- [ ] CI/CD pipeline runs validate, audit, style, PHPStan, Deptrac, unit/integration tests, security scan, image scan, staging deploy, and gated prod rollout.
- [ ] Rollback playbook verified (image revert + backward-compatible DB schema + queue restart).

---

## 6. Documentation Checklist

Aligned with [documentation-standards.md](../../.ai/standards/documentation-standards.md):

- [ ] Root `README.md` covers architecture mode (Clean PHP / Laravel), PHP extensions, setup, scripts, and governance links.
- [ ] `.env.example` documents every required and optional variable with safe placeholders.
- [ ] `openapi/` 3.1 spec updated for all `/api/v1/` endpoints and RFC 9457 error shapes.
- [ ] `docs/adr/` records key decisions (Clean PHP vs Laravel, DB engine, migration tool, queue driver, deployment topology).
- [ ] `docs/runbooks/` includes incident triage, deploy, rollback, PHP-FPM tuning/restart, DB restore, and secret rotation playbooks.
- [ ] `CODEOWNERS` protects auth, security middleware, DB migrations, billing, Docker/Nginx configs, and CI workflows.
- [ ] `CHANGELOG.md` updated for releases with breaking changes and migration instructions.
- [ ] `.ai/memory/project-standards.md` updated whenever PHP version, extensions, or invariants change.

---

## 7. Definition of Done Checklist

A task, PR, or release milestone is **NOT done** until every applicable gate passes:

- [ ] Diff is minimal, cohesive, and scoped strictly to the task (zero dead code, debug dumps like `var_dump`/`dd`, or unrelated refactors).
- [ ] `composer validate --strict` and `composer audit` pass cleanly.
- [ ] `php-cs-fixer --dry-run` (or `pint --test`), `phpstan analyse`, and `deptrac analyse` pass with zero errors.
- [ ] Unit, integration (real DB), authz/tenant-isolation, and regression tests pass.
- [ ] Security controls (strict types, zero superglobals in modules, bound PDO params, authz, Argon2id/HMAC, secrets) verified.
- [ ] Migrations, OpenAPI spec, `.env.example`, and ADRs updated where contracts or schema changed.
- [ ] All PR comments resolved, required `CODEOWNERS` approvals obtained, and CI checks green.
- [ ] Exact verification commands and outcomes reported concisely, noting any unverified gaps.
