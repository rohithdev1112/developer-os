# PHP 8.3+ / Laravel Production Checklist

Verify before deploying PHP APIs, Laravel applications, or Clean PHP services to production.

---

## Code Quality & Static Analysis `[BLOCKER]`

- [ ] `declare(strict_types=1);` present in all project PHP files.
- [ ] Formatter (`pint --test` or `php-cs-fixer --dry-run`) passes PER-CS 2.0 / PSR-12.
- [ ] Static analysis (`phpstan analyse` level 8+ or Psalm) passes with zero new baseline errors.
- [ ] `composer validate --strict` and `composer audit` pass; `composer.lock` committed; production installed with `--no-dev --optimize-autoloader --classmap-authoritative`.
- [ ] Pest / PHPUnit test suite green against real DB (including authz & cross-tenant negative tests).

## Security Hardening `[BLOCKER]`

- [ ] `APP_DEBUG=false`, `display_errors = Off`, `log_errors = On`, `expose_php = Off`.
- [ ] Zero SQL interpolation (`DB::raw`/`whereRaw`/`orderByRaw` strictly allowlisted); PDO `ATTR_EMULATE_PREPARES => false` and `ATTR_ERRMODE => ERRMODE_EXCEPTION`.
- [ ] Password hashing configured to `argon2id` (or bcrypt cost >= 12); constant-time `hash_equals()` for tokens/HMACs.
- [ ] Mass assignment blocked (explicit `$fillable`, never `$guarded = []`; pass `FormRequest::validated()` only).
- [ ] Blade escaping (`{{ }}`) used by default; zero untrusted `{!! !!}`, `eval`, `unserialize`, `extract`, or unsanitized shell calls.
- [ ] Session cookies hardened (`secure`, `httponly`, `samesite=lax`, `use_strict_mode=1`); session regenerated on login.
- [ ] File uploads validate MIME via `finfo`, cap size, store outside public webroot with random UUID names.
- [ ] Policies/Gates enforced server-side on every controller, API route, and queued job.

## Runtime, OPcache & Laravel Optimization `[HIGH]`

- [ ] OPcache enabled and tuned (`opcache.validate_timestamps=0` in immutable container deploys, sufficient memory & interned strings).
- [ ] PHP-FPM `pm.max_children` calculated from measured worker RSS vs container memory limit; `request_terminate_timeout` set.
- [ ] Laravel caches warmed at build/deploy (`config:cache`, `route:cache`, `event:cache`, `view:cache`) — zero `env()` calls outside `config/*.php`.
- [ ] `Model::shouldBeStrict()` active in local/staging to catch N+1 lazy loads.
- [ ] Nginx blocks direct HTTP execution of `.php` inside upload/storage directories and hides `.env`/`.git` dotfiles.
- [ ] Queue workers supervised (Supervisor/systemd/K8s) and gracefully restarted (`queue:restart`) on every release; failed jobs alerted.
- [ ] Money/tax calculations use integer minor units or `brick/math` (`BigDecimal`), never native `float`.
