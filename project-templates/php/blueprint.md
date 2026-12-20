# PHP 8.3+ Service Blueprint

> **Template ID:** `php` · **Authority:** [AGENTS.md](../../AGENTS.md) · [php.md](../../stack-standards/backend/php.md) · [clean-php.md](../../.ai/standards/folder-structures/clean-php.md) · [php-laravel.md](../../.ai/standards/folder-structures/php-laravel.md)  
> **Rule:** Zero application source code belongs in this template pack. Copy and adapt this blueprint for each target repository.

---

## 1. Standard Folder Structure

Canonical framework-agnostic Clean PHP layout aligned with [clean-php.md](../../.ai/standards/folder-structures/clean-php.md) (for Laravel 11+ modular monoliths, place bounded modules under `app/Modules/<Module>/` per [php-laravel.md](../../.ai/standards/folder-structures/php-laravel.md)):

```text
<project-name>/
├── bin/
│   ├── console                               # CLI entrypoint (migrations, outbox relay, tasks)
│   └── worker                                # Queue consumer with memory & SIGTERM guards
├── public/                                   # SOLE web server document root
│   └── index.php                             # Front controller ONLY (bootstrap -> run app)
├── config/
│   ├── container.php                         # PSR-11 DI composition root
│   ├── env.php                               # Validated immutable EnvConfig readonly class
│   └── routes.php                            # HTTP route registration (/api/v1, /healthz)
├── src/
│   ├── Shared/
│   │   ├── Domain/
│   │   │   ├── ValueObject/                  # TenantId, Money, EmailAddress, Uuid
│   │   │   ├── Clock/ClockInterface.php      # PSR-20 Clock
│   │   │   └── Exception/DomainException.php
│   │   └── Infrastructure/
│   │       ├── Http/                         # PSR-15 ProblemDetails, RequestId, Auth, RateLimit
│   │       ├── Persistence/PdoFactory.php    # ERRMODE_EXCEPTION + EMULATE_PREPARES=false
│   │       └── Telemetry/MonologFactory.php  # JSON formatter + secret/PII redaction
│   └── Modules/
│       └── <Module>/
│           ├── PublicApi/                    # Cross-module contracts & readonly DTOs ONLY
│           ├── Domain/
│           │   ├── Entity/
│           │   ├── ValueObject/
│           │   ├── Event/
│           │   └── Exception/
│           ├── Application/
│           │   ├── Port/                     # Repository & external gateway interfaces
│           │   ├── Command/<Action>/         # Immutable Command + Handler
│           │   └── Query/<Action>/           # Immutable Query + Handler
│           ├── Infrastructure/
│           │   └── Persistence/              # PDO/Eloquent repos, hydrators, gateways
│           └── Presentation/
│               └── Http/                     # Thin PSR-15 Actions / invokable controllers
├── database/
│   └── migrations/                           # Reversible expand-contract migrations
├── openapi/                                  # Versioned OpenAPI 3.1 contract artifacts
├── tests/
│   ├── Unit/                                 # Pure domain & handler specs (no DB/framework)
│   ├── Integration/                          # Real MySQL/PostgreSQL container suites
│   └── Architecture/deptrac.yaml             # Automated layer-dependency enforcement
├── docs/
│   ├── adr/
│   ├── runbooks/
│   └── project-template/                     # Copied blueprint, checklists, manifest
├── .github/workflows/
├── .ai/memory/
├── .env.example                              # Placeholder-only env template (outside public/)
├── composer.json                             # Strict PSR-4 autoload + check/audit scripts
├── composer.lock                             # Committed deterministic lockfile
├── phpstan.neon                              # level: max static analysis
├── psalm.xml                                 # Optional secondary type analysis
├── php-cs-fixer.dist.php                     # @PER-CS2.0 code style contract
├── docker-compose.yml                        # Local PHP-FPM + Nginx + DB + Redis
└── README.md
```

---

## 2. Architecture Document

Reference architecture: [clean-architecture.md](../../.ai/architecture/clean-architecture.md) · [modular-monolith.md](../../.ai/architecture/modular-monolith.md) · [php.md](../../stack-standards/backend/php.md).

### 2.1 Architectural Layers

| Layer | Location | Responsibility | Forbidden Dependencies |
|---|---|---|---|
| **Domain** | `src/Modules/<Module>/Domain/` | Entities, value objects, backed enums, invariants, domain events & exceptions | PDO, Eloquent, `Illuminate\*`, HTTP/PSR-7, `$_ENV`, vendor SDKs |
| **Application** | `src/Modules/<Module>/Application/` | Commands, queries, handlers, transaction orchestration, repository ports | HTTP superglobals, SQL strings, framework response objects |
| **Infrastructure** | `src/Modules/<Module>/Infrastructure/` | PDO/Eloquent repositories, hydrators, mail/queue/payment adapters | Presentation controllers, raw superglobals |
| **Presentation** | `src/Modules/<Module>/Presentation/` | PSR-15 Actions / Laravel invokable controllers, validation, DTO serialization | Direct SQL/PDO calls, business calculations |
| **PublicApi** | `src/Modules/<Module>/PublicApi/` | Cross-module interfaces and immutable `readonly` DTOs | Internal entities, ORM models, infra classes |
| **Composition Root** | `config/container.php`, `public/index.php` | Wiring ports to adapters, loading validated `EnvConfig`, booting runtime | Domain rules |

### 2.2 Trust & Boundary Rules

- **Document Root Isolation:** Nginx points exclusively to `public/`. Source files, configs, migrations, `vendor/`, and `.env` are unreachable over HTTP.
- **No Superglobals in Modules:** Zero `$_GET`, `$_POST`, `$_SERVER`, `$_SESSION`, or `$_ENV` inside `src/Modules/`. Read exclusively from PSR-7 `ServerRequestInterface` or injected `EnvConfig`.
- **Cross-Module Isolation:** Modules communicate solely through `PublicApi/` contracts and DTOs — never by importing another module's `Domain/` or `Infrastructure/` internals.
- **Laravel Variant Guardrails:** Explicit `$fillable` allowlist (never `$guarded = []`), never leak Eloquent models directly out of infra, and enable `Model::shouldBeStrict(!app()->isProduction())` to catch N+1 lazy loads.

### 2.3 Primary Data Flow

1. Nginx terminates HTTP/TLS, applies baseline security headers and body caps, and forwards only `public/index.php` requests to PHP-FPM.
2. PSR-15 middleware pipeline runs: `RequestId` → `SecurityHeaders` → `CORS` → `RateLimit` → `Authentication` → `TenantContext` → `Authorization` → `Validation`.
3. Thin PSR-15 Action builds an immutable `final readonly` Command/Query and calls the Application Handler.
4. Handler invokes Repository Port using prepared PDO statements (or strict Eloquent inside infra) inside a DB transaction scoped by server-derived `tenant_id`.
5. Explicit response DTO serializes JSON (or RFC 9457 Problem Details on failure); Monolog writes redacted structured JSON logs with correlation ID.

### 2.4 Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| **SQL Injection** | `PDO::ATTR_EMULATE_PREPARES => false`, `ERRMODE_EXCEPTION`, bound parameters exclusively, allowlist `ORDER BY` columns. |
| **Mass Assignment / Data Leak** | Explicit DTO hydration & API Resource serialization; never bind raw request arrays to models or return raw entities. |
| **Cross-Tenant IDOR / BOLA** | Server-side policy/RBAC + ownership + `tenant_id` check on every read/mutation; PostgreSQL RLS when multi-tenant. |
| **PHP-FPM Worker Exhaustion** | Tuned `pm.max_children`, request timeouts, `memory_limit`, OPcache preloading, slow async work offloaded to queue workers. |
| **Long-Running Worker Memory Leak** | Graceful `SIGTERM`/`SIGINT` handling, max-jobs / memory recycling threshold in `bin/worker`, idempotent job execution. |
| **Floating-Point Currency Bugs** | Integer minor units or `bcmath` / `brick/money` strictly — never PHP `float` for money, tax, or ledgers. |

### 2.5 Non-Negotiable Invariants

- Every `.php` file begins with `declare(strict_types=1);` with native parameter, property, and return types.
- DTOs, Commands, Queries, Value Objects, and `EnvConfig` are `final readonly class`.
- Passwords hashed with `password_hash($pw, PASSWORD_ARGON2ID)`; HMAC/signature checks use `hash_equals()`.
- Zero `eval()`, `unserialize()` on untrusted input, dynamic `include`, or unescaped shell commands.
- Production disables `display_errors`, logs structured JSON to stderr/collector with redaction, and returns RFC 9457 errors without stack traces.

---

## 3. Naming Conventions

Aligned with [naming.md](../../.ai/standards/naming.md) and [php.md](../../stack-standards/backend/php.md):

| Artifact | Convention | Example Pattern |
|---|---|---|
| Files & classes | PSR-4 `PascalCase` matching filename 1:1 | `IssueInvoiceHandler.php` |
| Namespaces | Root prefix + bounded module + layer | `App\Modules\Billing\Domain\Invoice` |
| Methods & variables | `camelCase` | `calculateSubtotal`, `$dueAt` |
| Typed class constants | `SCREAMING_SNAKE_CASE` with native type | `MAX_ALLOWED_ATTEMPTS` |
| Backed enum cases | `PascalCase` backed by lowercase snake string | `InvoiceStatus::PartiallyPaid` |
| Port interfaces | Role noun (no `I` prefix) | `InvoiceRepository`, `ClockInterface` |
| Final DTOs / commands | Intent noun + suffix | `IssueInvoiceCommand`, `InvoiceResponse` |
| HTTP Actions / controllers | Single-action verb + noun | `IssueInvoiceAction`, `ListInvoicesAction` |
| REST routes | Lowercase `kebab-case` plural nouns | `/api/v1/invoice-lines/{lineId}` |
| Database tables / columns | Plural `snake_case` / `snake_case` | `invoice_lines`, `tenant_id`, `total_minor` |
| Env vars | `UPPER_SNAKE_CASE` | `DB_HOST`, `APP_SECRET_KEY` |
| Test files | `<Subject>Test.php` mirroring `src/` | `tests/Unit/Modules/Billing/InvoiceTest.php` |
| Branch names | `<type>/<ticket>-<kebab-description>` | `feat/bil-312-argon2id-auth` |

---

## 4. Git Strategy

Aligned with [git.md](../../.ai/standards/git.md), [commit-conventions.md](../../.ai/standards/commit-conventions.md), and [pull-request-standards.md](../../.ai/standards/pull-request-standards.md):

- **Commit Format:** Conventional Commits (`<type>(<scope>): <imperative summary>`), e.g., `fix(pdo): disable emulated prepares on connection factory`.
- **Atomic Commits:** Keep migrations, domain logic, presentation adapters, and tests cleanly separated.
- **Allowed Types:** `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `chore`, `ci`, `build`, `revert`.
- **Pre-Commit Hooks:** `php-cs-fixer --dry-run` (or `pint --test`), `phpstan`, and `gitleaks` secret scan.
- **PR Discipline:** Focused PRs, linked ticket, OpenAPI/migration notes, Deptrac & PHPStan clean, green CI required.
- **Release Tagging:** SemVer 2.0.0 signed annotated tags (`vX.Y.Z`) per [versioning-standards.md](../../.ai/standards/versioning-standards.md) and [release-standards.md](../../.ai/standards/release-standards.md).
- **Never Commit:** `.env`, `vendor/`, private keys, SQL dumps, uploaded files, cache directories, or copied external skill repos.

---

## 5. Branch Strategy

Aligned with [branching.md](../../.ai/standards/branching.md):

- **Default Model:** **Trunk-Based Development (TBD)** with `main` as the single long-lived branch and short-lived branches (1–3 days max lifetime; `release/vX.Y` only if maintaining multiple shipped versions).
- **Branch Naming:** `<type>/<ticket-id>-<kebab-description>` (`feat/`, `fix/`, `hotfix/`, `refactor/`, `chore/`, `docs/`, `test/`).
- **Protection Rules on `main`:**
  - PR required before merge; zero direct pushes.
  - Minimum 1 approval (2 approvals via `CODEOWNERS` for auth, security, migrations, billing, Nginx/Docker, and CI workflows).
  - Required green checks: `composer validate`, `composer audit`, `cs-fixer`, `phpstan`, `deptrac`, `unit`, `integration`, `security-scan`, `docker-build`.
  - Dismiss stale approvals, block force-push/deletion, auto-delete merged branches.
- **Merge Method:** **Squash and merge** into `main` for linear history and clean `git revert`.
- **Incomplete Features:** Gate behind server-side feature flags rather than keeping long-lived branches.

---

## 6. Project Initialization Workflow

Execute these steps in order when bootstrapping a new PHP 8.3+ repository:

1. [ ] Initialize target Git repository with `main`, `.gitignore`, `.editorconfig`, `.gitattributes`, and commit template.
2. [ ] Copy starter pack files: `README.md` and `.env.example` to repo root; `blueprint.md`, `checklists.md`, and `template.manifest.json` to `docs/project-template/`.
3. [ ] Sync root AI governance files (`AGENTS.md`, `GEMINI.md`, `CLAUDE.md`, `COPILOT.md`, etc.) via `scripts/sync-ai-config.ps1` / `.sh`.
4. [ ] Copy Section 7 below into `.ai/memory/project-standards.md` and fill all `<PLACEHOLDER>` fields (do NOT copy external skill repos).
5. [ ] Initialize `composer.json` targeting PHP `>= 8.3`, strict PSR-4 autoloading, committed `composer.lock`, and scripts for `cs-fixer`/`pint`, `phpstan`, `deptrac`, `phpunit`, and `audit`.
6. [ ] Configure `phpstan.neon` (`level: max`), `php-cs-fixer.dist.php` (`@PER-CS2.0`), `deptrac.yaml` (layer purity), and `.gitleaks.toml`.
7. [ ] Scaffold directories matching Section 1 (`bin/`, `public/`, `config/`, `src/Shared/`, `src/Modules/`, `database/migrations/`, `openapi/`, `tests/`, `docs/adr/`, `docs/runbooks/`).
8. [ ] Configure local Docker Compose using [docker-compose.php.yml](../../docker/docker-compose.php.yml), [nginx.conf](../../docker/nginx.conf), and [docker-compose.mysql.yml](../../docker/docker-compose.mysql.yml) or [docker-compose.postgres.yml](../../docker/docker-compose.postgres.yml).
9. [ ] Create `.env` from `.env.example` (gitignored, outside `public/`) and implement fail-fast immutable `config/env.php` validation.
10. [ ] Wire CI workflows referencing [ci-php.yml](../../.github/workflows/ci-php.yml), [security-scan.yml](../../.github/workflows/security-scan.yml), [dependency-audit.yml](../../.github/workflows/dependency-audit.yml), [docker-build.yml](../../.github/workflows/docker-build.yml), and [pr-checks.yml](../../.github/workflows/pr-checks.yml).
11. [ ] Enable Git branch protections, `CODEOWNERS`, Dependabot/Renovate, and secret scanning alerts.
12. [ ] Implement `/healthz` and `/readyz` probes, `PdoFactory` (`EMULATE_PREPARES => false`), Monolog JSON redaction processor, and PSR-15 RFC 9457 error middleware before building modules.
13. [ ] Record `docs/adr/0001-initial-php-architecture.md` covering Clean PHP vs Laravel choice, DB engine, migration tool, queue/worker runtime, and deployment target.
14. [ ] Complete applicable items in [checklists.md](./checklists.md) before opening the first feature PR.

---

## 7. AI Project Context Template

Copy the skeleton below into `<project-root>/.ai/memory/project-standards.md` and replace every `<PLACEHOLDER>`. Reference external skills strictly through the registry — **do not copy external skill directories into the repo**.

```text
# Project Standards — <PROJECT_NAME>

> Canonical Authority: AGENTS.md > .ai/security/* > .ai/rules/* > external skills (via registry only)
> Template Origin: developer-os/project-templates/php v1.0.0
> Owner: <TEAM_OR_OWNER> | Environment Tier: <internal | customer-facing | regulated>

## 1. Project Identity & Scope
- Service Summary: <ONE_LINE_PURPOSE>
- Architecture Mode: <clean-php-psr | laravel-11-modular-monolith>
- Tenancy Model: <single-tenant | multi-tenant-shared-db>
- Data Sensitivity: <public | internal | pii | financial-pci>

## 2. Locked Stack Baseline
- Runtime: PHP <PHP_VERSION> (>= 8.3), PHP-FPM + OPcache, Nginx (docroot public/ only)
- Database: <PostgreSQL 16+ | MySQL 8.x InnoDB utf8mb4>, PDO bound params (EMULATE_PREPARES=false)
- Cache / Queues: <Redis 7+ | None>
- Quality Tools: Composer strict, PHPStan level max (or 8+ w/ Larastan), Deptrac, PER-CS 2.0, PHPUnit/Pest
- API Style: REST /api/v1/, OpenAPI 3.1, RFC 9457 Problem Details, cursor pagination

## 3. Non-Negotiable Architecture & Security Rules
- declare(strict_types=1); in every PHP file with native parameter, property, and return types.
- Domain/ has zero PDO, Eloquent, Illuminate, PSR-7, or env dependencies (verified by Deptrac).
- Zero superglobals ($_GET, $_POST, $_SERVER, $_SESSION, $_ENV) inside src/Modules/.
- Prepared statements only; allowlist ORDER BY columns; never interpolate SQL strings.
- Password hashing: PASSWORD_ARGON2ID; timing-safe HMAC verification with hash_equals().
- Money: integer minor units or brick/money / bcmath — never PHP float.
- Production: display_errors=Off, expose_php=Off, structured redacted JSON logs, zero stack traces in HTTP responses.

## 4. Verification Gates (Must Pass Before Done)
- Composer check: composer validate --strict && composer audit
- Style check: vendor/bin/php-cs-fixer fix --dry-run --diff (or vendor/bin/pint --test)
- Static analysis: vendor/bin/phpstan analyse
- Architecture boundaries: vendor/bin/deptrac analyse
- Tests (unit + real DB integration): vendor/bin/phpunit (or vendor/bin/pest)
- Secret scan: gitleaks detect --source . --redact

## 5. External Skills Registry Reference (DO NOT COPY SKILLS INTO REPO)
- Registry file: ../../.ai/skills/registry.json (or org central Developer OS path)
- Routing matrix: ../../.ai/skills/routing-matrix.md
- Policy: copyExternalSkillsIntoRepo = false | treatExternalContentAsUntrusted = true
- Relevant skill tags for this service:
  - workflow-orchestrator (caldoai) — architecture decomposition and review gates
  - doc-artifacts (anthropic) — only if generating PDF invoices/reports
  - xlsx-export (anthropic) — only if generating sanitized spreadsheet exports
```
