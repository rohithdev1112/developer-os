# PHP Production Performance & Profiling

> **Scope:** OPcache, preloading, JIT trade-offs, autoloader tuning, query/cache efficiency, memory hygiene, and profiling workflows for PHP 8.3+.

---

## 1. OPcache Production Tuning (`php.ini`)

OPcache is the single highest-impact PHP performance lever. Never run production with `validate_timestamps = 1` (causes `stat()` syscalls per request and race conditions during deploys).

```ini
[opcache]
opcache.enable = 1
opcache.enable_cli = 0                    ; Enable selectively only for long-running CLI frameworks if verified
opcache.validate_timestamps = 0           ; Immutable symlink releases: reload FPM / reset OPcache on deploy
opcache.memory_consumption = 256          ; Size to 2x actual code footprint (check opcache_get_status())
opcache.interned_strings_buffer = 32      ; Eliminates duplicate immutable string allocations across workers
opcache.max_accelerated_files = 40000     ; Must exceed total PHP file count (find . -name '*.php' | wc -l)
opcache.max_wasted_percentage = 5
opcache.save_comments = 1                 ; REQUIRED for PHP attributes/Doctrine/annotations/validation
opcache.enable_file_override = 1          ; Optimizes file_exists/is_file/is_readable via OPcache
opcache.fast_shutdown = 1

; Realpath cache (critical with deep vendor/ trees & symlinked releases)
realpath_cache_size = 4096K
realpath_cache_ttl = 600
```

Monitor OPcache hit rate (target **> 99.5%**), free memory (**> 20% headroom**), and `oom_restarts` (**must be 0**). High `manual_restarts` or `oom_restarts` causes severe latency spikes under traffic.

---

## 2. Preloading (`opcache.preload`) Rules

Preloading loads hot framework/application classes into shared memory once at FPM master startup:
- Measure before adopting: yields ~5–15% CPU/latency improvement on large Laravel/Symfony apps, minimal benefit on tiny APIs.
- Generate the preload script from production profile traces or framework warmers—never blindly preload all of `vendor/` (wastes SHM and breaks on dev/optional dependency classes).
- Remember: **preloading requires a full PHP-FPM restart** (`systemctl restart`, or container roll in K8s) to reload modified preloaded classes. Blue/green or rolling container deploys eliminate restart hiccups.
- Set `opcache.preload_user = www-app` when PHP-FPM master starts as `root`.

---

## 3. JIT Compilation Trade-Offs

- **Standard I/O-bound web/CRUD APIs** (waiting on PostgreSQL, Redis, external HTTP): PHP 8.3 JIT offers **0–3% benefit** and increases memory pressure, complexity, and crash surface. Default: `opcache.jit = off` (`0`).
- **CPU-bound workers** (PDF generation, image math, parsers, heavy serialization, crypto/compression loops): benchmark `opcache.jit = tracing` (`1255`) with `opcache.jit_buffer_size = 64M` against realistic inputs and verify memory stability before enabling in production.

---

## 4. Autoloader & Framework Boot Optimizations

1. Always deploy with `composer install --no-dev --classmap-authoritative --apcu-autoloader`.
2. Ensure APCu is enabled and sized (`apc.shm_size = 64M`) when `--apcu-autoloader` is used.
3. Cache framework metadata during build (Laravel: `config:cache`, `route:cache`, `event:cache`, `view:cache`; Symfony: compiled DI container + `APP_ENV=prod APP_DEBUG=0`).
4. Avoid filesystem scans, XML/YAML parsing, or reflection discovery on every request—resolve at build time.

---

## 5. Database & N+1 Elimination

Most "slow PHP" incidents are actually database round-trip problems:
- Cap request query count via APM assertions in staging/dev (e.g., flag any endpoint issuing > 20 SQL queries).
- Eager-load relationships deliberately (`->with(['customer:id,name', 'lines'])`) with explicit column selection.
- Use `DB::select` / PDO projections directly for read-heavy dashboards and exports instead of hydrating thousands of Eloquent models.
- Process large batch jobs in cursor/keyset chunks (`chunkById(500)`), never `Model::all()`.
- Validate hot queries with `EXPLAIN (ANALYZE, BUFFERS)` on production-shaped row counts.

---

## 6. Redis Caching Patterns & Stampede Protection

- **Key namespacing:** Include version, environment, and tenant scope: `v1:{env}:tenant:{tenant_id}:plan:{id}`. Never share unscoped cache keys across tenants.
- **Bounded TTL with jitter:** Add ±10–15% random jitter to TTLs so thousands of keys populated together don't expire simultaneously.
- **Stampede / dogpile protection:** Guard expensive cache-miss recomputations with atomic locks (`Cache::lock(...)->block(...)`) or probabilistic early expiration (XFetch).
- **Avoid Redis as an unbounded dump:** Set `maxmemory-policy allkeys-lru` (for pure cache Redis, separate from queue/session Redis which **must** use `noeviction`!).
- **Compression & payload size:** Keep cached values small (< 100 KB). Use `igbinary` serialization if supported cleanly and avoid caching raw Eloquent model graphs carrying internal metadata.

---

## 7. Long-Running Runtimes (Octane / RoadRunner / Swoole / Workers)

If running persistent PHP workers instead of classic shared-nothing PHP-FPM:
- **Reset all request-scoped state** (auth user, tenant context, correlation ID, DB transactions, static arrays, singletons) between requests. Cross-request state leakage is a critical security bug (serving User A's session/tenant to User B).
- **Never inject request/container state into singleton services**; resolve per-request or pass explicitly as method arguments.
- Enforce `max_requests` cycling (e.g., 500–2000 requests) and alert on monotonic worker RSS growth.

---

## 8. Production Profiling Workflow

| Tool | Use Case | Safe in Prod? |
|---|---|---|
| **OpenTelemetry spans** | Always-on distributed trace timing (HTTP, SQL, Redis, outbound calls) | Yes (sampled) |
| **Excimer / Continuous Profiler** (Pyroscope, Datadog) | Always-on low-overhead CPU flamegraphs | Yes (~1% overhead) |
| **Blackfire / Tideways** | On-demand wall-time, memory, SQL, and call-graph diff profiling | Yes (header-triggered) |
| **SPX** | Lightweight staging/local flamegraphs | Staging / Dev only |
| **Xdebug** | Step debugging & deep local inspection | **NEVER** in production (10–30x slowdown + attack surface) |

Optimization rule: establish baseline P50/P95/P99 latency and memory before changing code, change **one** bottleneck at a time, and re-measure under comparable concurrency.
