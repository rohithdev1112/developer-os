# Project Blueprint: Clean Modern PHP 8.3+ REST API

> **Runtime:** PHP 8.3+ (`declare(strict_types=1);`), Nginx + PHP-FPM, OPcache, PostgreSQL 16+ or MySQL 8.x  
> **Quality Gates:** Composer, PHPStan Level 9 (`phpstan-template.neon`), PHP-CS-Fixer (PER-CS 2.0), Pest / PHPUnit

---

## 1. Repository Layout

```text
<project-name>/
├── public/
│   └── index.php                 # Front controller (ONLY web-exposed directory)
├── src/
│   ├── Http/
│   │   ├── Controller/           # templates/php/controller-template.php
│   │   └── Middleware/           # RequestId, Auth, RateLimit, SecurityHeaders, Cors
│   ├── Modules/<Domain>/
│   │   ├── Application/          # templates/php/service-template.php
│   │   ├── Domain/Dto/           # templates/php/dto-template.php
│   │   └── Infrastructure/       # templates/php/repository-template.php
│   └── Shared/                   # Config, PdoFactory, ProblemDetails, Logger
├── db/migrations/                # Versioned SQL migrations
├── tests/
│   ├── Unit/
│   └── Integration/
├── composer.json                 # templates/php/composer-template.json
├── phpstan.neon                  # templates/php/phpstan-template.neon
└── docker/                       # Hardened Nginx + PHP-FPM multi-stage Dockerfile
```

---

## 2. Non-Negotiable PHP Security Rules

- Every `.php` file starts with `declare(strict_types=1);`.
- PDO configured with `ATTR_EMULATE_PREPARES => false` and `ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION`.
- Password hashing via `password_hash($pwd, PASSWORD_ARGON2ID)` and verification via `password_verify()`.
- Cryptographic randomness only via `random_bytes()` / `random_int()` — never `rand()` / `mt_rand()`.
- Constant-time token/HMAC comparisons via `hash_equals()`.
- Never use `eval()`, `unserialize()` on untrusted input, dynamic `include` from request data, or raw shell interpolation.
- Production `php.ini`: `display_errors = Off`, `log_errors = On`, `expose_php = Off`, `session.cookie_httponly = 1`, `session.cookie_secure = 1`, `session.cookie_samesite = Lax`.

---

## 3. Verification Pipeline

```bash
composer run cs:check
composer run analyse
composer run test
composer run security:audit
```
