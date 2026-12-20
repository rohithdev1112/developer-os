# Folder Structure Blueprint: Clean PHP (Framework-Agnostic, PHP 8.3+)

> **Scope:** Pure PHP 8.3+ modular service/API architecture (PSR-4, PSR-7/PSR-15 HTTP, PSR-11 DI, PSR-3 Logger, PDO/Doctrine) with zero framework coupling in Domain or Application layers.

---

## 1. Canonical Directory Tree

```text
clean-php-service/
├── bin/
│   ├── console                               # CLI entrypoint (migrations, outbox relay, jobs)
│   └── worker                                # Long-running queue consumer with memory/signal guard
├── public/
│   └── index.php                             # Front controller ONLY (loads Bootstrap -> runs App)
├── config/
│   ├── container.php                         # PSR-11 DI Composition Root
│   ├── env.php                               # Validated immutable EnvConfig readonly class
│   └── routes.php
├── src/
│   ├── Shared/
│   │   ├── Domain/
│   │   │   ├── ValueObject/                  # TenantId, Money, EmailAddress, Uuid
│   │   │   ├── Clock/ClockInterface.php      # PSR-20 Clock
│   │   │   └── Exception/DomainException.php
│   │   └── Infrastructure/
│   │       ├── Http/                         # PSR-15 ProblemDetailsMiddleware, RequestIdMiddleware
│   │       ├── Persistence/PdoConnectionFactory.php
│   │       └── Telemetry/MonologFactory.php  # JSON formatter + secret redaction processor
│   └── Modules/
│       └── Invoicing/
│           ├── PublicApi/                    # Cross-module Contract interfaces & readonly DTOs
│           ├── Domain/
│           │   ├── Entity/Invoice.php
│           │   ├── ValueObject/InvoiceNumber.php
│           │   ├── Event/InvoiceIssued.php
│           │   └── Exception/
│           ├── Application/
│           │   ├── Port/InvoiceRepository.php
│           │   ├── Command/IssueInvoice/
│           │   │   ├── IssueInvoiceCommand.php
│           │   │   └── IssueInvoiceHandler.php
│           │   └── Query/GetInvoice/
│           │       └── GetInvoiceHandler.php
│           ├── Infrastructure/
│           │   └── Persistence/
│           │       ├── PdoInvoiceRepository.php
│           │       └── InvoiceHydrator.php
│           └── Presentation/
│               └── Http/IssueInvoiceAction.php  # PSR-15 RequestHandlerInterface
├── database/
│   └── migrations/                           # Phinx / Doctrine Migrations (reversible, non-blocking)
├── tests/
│   ├── Unit/
│   ├── Integration/                          # Real Postgres/MySQL container
│   └── Architecture/deptrac.yaml
├── composer.json                             # Strict PSR-4 autoload + scripts
├── phpstan.neon                              # level: max
├── psalm.xml
└── php-cs-fixer.dist.php                     # @PER-CS2.0
```

---

## 2. Clean PHP Architectural Rules

- **PSR Compliance:** Use `PSR-4` autoloading, `PSR-7` HTTP messages, `PSR-15` handlers/middleware, `PSR-11` DI container, `PSR-3` logging, and `PSR-20` Clock (`Psr\Clock\ClockInterface`).
- **Immutability by Default:** Model Commands, Queries, DTOs, Value Objects, and Config as `final readonly class` (PHP 8.2/8.3+).
- **No Superglobals in App Code:** Zero `$_GET`, `$_POST`, `$_SERVER`, `$_SESSION`, or `$_ENV` inside `src/Modules/`. Read exclusively from PSR-7 `ServerRequestInterface` or injected `EnvConfig`.
- **Prepared Statements Only:** Configure PDO with `PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION` and `PDO::ATTR_EMULATE_PREPARES => false`.
- **Exhaustive `match` & Backed Enums:** Model domain states as `enum InvoiceStatus: string` with transition methods using strict `match`.
- **Password & Crypto:** Use native `password_hash($pw, PASSWORD_ARGON2ID)` and `hash_equals()` for timing-safe HMAC verification.

---

## 3. Verification Checklist

- [ ] `deptrac` confirms `Domain` has zero dependencies outside `Shared\Domain` and PHP stdlib (plus pure value libs like `brick/money` if approved).
- [ ] `phpstan` (`level: max`), `php-cs-fixer --dry-run`, `composer validate --strict`, and `composer audit` pass in CI.
- [ ] Zero superglobals (`$_GET`/`$_POST`/`$_ENV`) referenced outside `config/` and `public/index.php`.
- [ ] PDO uses `ATTR_EMULATE_PREPARES => false` with bound parameters everywhere.
- [ ] Workers handle `SIGTERM`/`SIGINT` cleanly and recycle safely to prevent memory leaks.
