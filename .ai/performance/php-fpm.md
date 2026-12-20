# Performance: PHP 8.3+, PHP-FPM, OPcache & Laravel Tuning

> **Purpose:** Production runtime tuning for PHP 8.3+/8.4 applications (plain PHP, Laravel, Symfony) covering PHP-FPM worker sizing math, OPcache/JIT, Composer autoload optimization, N+1/memory discipline, and Laravel Octane considerations.  
> **Companions:** [database-tuning.md](./database-tuning.md), [caching-strategies.md](./caching-strategies.md), [load-testing.md](./load-testing.md).

---

## 1. PHP-FPM Process Pool Sizing Math (Never Guess `pm.max_children`)

Oversizing `pm.max_children` triggers Linux OOM killer cascades; undersizing causes `504 Gateway Timeout` queues while CPU sits idle.

### Formula
```text
pm.max_children = floor( (Total RAM - OS/Nginx/Redis/DB Reserved RAM) / P95 Worker RSS )
```

Measure real worker RSS under production-like load:
```bash
ps -ylC php-fpm --sort:rss | awk '{sum+=$8; count++} END {print "Avg RSS (MB):", sum/count/1024}'
```

**Example (4 GB container, 1 GB reserved for OS/sidecars, 75 MB P95 worker RSS):**
`floor((4096 - 1024) / 75) = 40` workers max.

### Recommended Pool Settings (`/etc/php/8.3/fpm/pool.d/www.conf`)
```ini
pm = static                  ; Predictable peak performance & zero fork spikes for dedicated containers
; (Use pm = dynamic ONLY on shared multi-tenant hosts with bursty idle apps)
pm.max_children = 40
pm.max_requests = 1000       ; Recycle workers periodically to bound slow C-extension/library leaks

request_terminate_timeout = 30s  ; Match/beat Nginx fastcgi_read_timeout; never let stuck calls starve pool
request_slowlog_timeout = 2s
slowlog = /var/log/php-fpm-slow.log

clear_env = no               ; Only if injecting container env vars directly
catch_workers_output = yes
```

---

## 2. OPcache & JIT Production Config (`php.ini` / `opcache.ini`)

Target **OPcache hit rate `>= 99%`** and **zero timestamp stat syscalls** in immutable container deployments:

```ini
opcache.enable=1
opcache.enable_cli=0
opcache.memory_consumption=256        ; Increase to 512 if large monorepo/ERP hits 100% fill
opcache.interned_strings_buffer=32
opcache.max_accelerated_files=30000   ; Must exceed total PHP file count (vendor included)
opcache.validate_timestamps=0         ; Immutable containers ONLY (reload/restart FPM on deploy)
opcache.revalidate_freq=0
opcache.save_comments=1               ; Required by Doctrine/PHP Attributes/Laravel annotations
opcache.fast_shutdown=1

; JIT (PHP 8.3+): tracing mode helps CPU-bound parsing/calculations; negligible for pure I/O CRUD
opcache.jit=tracing
opcache.jit_buffer_size=128M
```

> **Note:** On traditional shared-disk zero-downtime symlink deploys (`current -> releases/123`), run `opcache_reset()` or graceful `USR2` reload of PHP-FPM immediately after atomic symlink swap so stale paths never linger (`realpath_cache_size=4096K`, `realpath_cache_ttl=600`).

---

## 3. Build-Time & Framework Optimizations

- **Composer production autoload:** `composer install --no-dev --optimize-autoloader --classmap-authoritative` (eliminates filesystem `file_exists()` lookups per class).
- **Laravel production bootstrap (run in Docker image build/deploy entrypoint):**
  - `php artisan config:cache`
  - `php artisan route:cache`
  - `php artisan view:cache`
  - `php artisan event:cache`
  - **Never** leave `APP_DEBUG=true`, Telescope full capture, or Debugbar enabled in production.
- **Eloquent / ORM Hygiene:**
  - Enable `Model::preventLazyLoading(!app()->isProduction())` in dev/staging/CI to kill N+1 queries before merge.
  - Use `select([...])` column projection instead of `SELECT *` on wide tables.
  - Use `chunkById(1000)` / `lazyById(1000)` for batch exports/jobs — never `Model::all()` on large tables (instant OOM).
  - Offload emails, webhooks, PDF rendering, and CSV generation to **Redis/SQS Queues (Horizon)** — never block FPM workers on slow third-party HTTP calls.

---

## 4. Persistent Runtimes (Laravel Octane / Swoole / FrankenPHP)

Consider FrankenPHP or Swoole when framework boot overhead (`~15–40ms` per request) dominates already-fast endpoints:
- Audit **all** static properties, singletons, and service containers for **cross-request state / tenant leaks** before enabling! A leaked `$currentTenant` or user auth object in a persistent worker is a **critical P0 security vulnerability**.
- Restart workers (`--max-requests=500–1000`) and ensure strict tenant scoping reset between requests.
- Never swap to Octane if the bottleneck is actually unindexed SQL queries or slow external APIs.
