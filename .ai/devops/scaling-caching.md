# Horizontal Scaling, Caching & Capacity Engineering

> **Scope:** Stateless service design, load balancing, multi-tier caching, stampede protection, distributed rate limiting, database scaling trajectory, resilience patterns, and load testing.

---

## 1. Stateless Application Tier Requirements

Horizontal autoscaling fails immediately if app instances retain local mutable state:
- **Sessions:** Store in Redis (dedicated session cluster with `noeviction`) or stateless encrypted signed cookies—never local `/var/lib/php/sessions` files.
- **Uploads & generated files:** Write directly to S3/R2/GCS object storage (preferably via short-lived presigned upload URLs bypassing app bandwidth!). Local disk is strictly ephemeral scratch (`/tmp`).
- **Caches & locks:** Use shared Redis/Memcached for distributed locks, rate limits, and shared caches; reserve APCu/in-process caches strictly for immutable per-deploy metadata (autoloader classmap, compiled config).
- **Idempotency & queues:** Externalized broker/DB—never in-memory arrays.

---

## 2. Scaling Triggers & Load Balancing

- **Scale out (horizontal)** on leading saturation signals: CPU (`60%–70%` sustained for 3m), request queue depth, PHP-FPM active worker utilization (`> 75%`), or queue consumer age—not raw memory alone (caches expand intentionally).
- **Scale safely:** Enforce asymmetric cooldowns (fast scale-out ~1–2 min, slow conservative scale-in ~10–15 min) and `maxReplicas` caps to prevent runaway cloud spend during DDoS/bot floods.
- **Spread placement:** Multi-AZ topology anti-affinity / Pod Topology Spread Constraints so single-AZ failure loses ≤ 33%–50% capacity.
- **LB health checks:** Dedicated fast `/health/ready` endpoint checking local readiness; drain deregistration delay ≥ graceful shutdown window.

---

## 3. Multi-Tier Caching Architecture

Cache as close to the caller as consistency requirements permit:

```text
Browser / Client Cache  (immutable hashed assets: max-age=31536000, immutable)
        │
CDN / Edge Cache        (public HTML/API with Cache-Control + ETag / s-maxage / stale-while-revalidate)
        │
Reverse Proxy Microcache (optional 1–5s GET burst shield for anonymous hot endpoints)
        │
Application Redis / APCu (tenant-prefixed computed reads, config, rate counters)
        │
Database Buffer Pool    (hot index/page cache in PostgreSQL/InnoDB RAM)
```

### Cache Correctness & Safety Rules
- **Never cache authenticated private responses at CDN/proxy layers** without strict `Cache-Control: private, no-store` (prevents catastrophic cross-user data leaks!).
- **Tenant-prefix every shared key:** `v2:{env}:t:{tenant_id}:{entity}:{id}`.
- **Stampede mitigation:** Combine singleflight/mutex locking, probabilistic early expiration, and `stale-while-revalidate` so hot-key expiration never floods the primary database.
- **Jittered TTLs:** Add ±10–15% randomness to expire keys smoothly instead of synchronized cache cliffs.
- **Separate Redis roles:** Cache Redis (`allkeys-lru`) must be isolated from Queue/Session/Lock Redis (`noeviction`) so cache pressure never evicts active jobs or distributed locks!

---

## 4. Distributed Rate Limiting

Protect APIs at two layers:
1. **Edge (WAF/CDN/Nginx):** Broad IP/ASN flood defense and L7 bot mitigation before hitting app compute.
2. **Application (Redis Lua token bucket / sliding window):** Fair per-tenant, per-API-key, and per-user quotas (separate tiers for read vs expensive write/export endpoints).

Return standard headers (`RateLimit-Limit`, `RateLimit-Remaining`, `RateLimit-Reset`, `Retry-After`) with `429 Too Many Requests`. Fail **open** (with alerting) on non-auth general read rate limits if cache Redis blips briefly, but fail **closed** (or fall back to local memory limit) on login/OTP/password-reset endpoints to prevent brute force!

---

## 5. Database Scaling Trajectory

Exhaust cheaper levers in exact order before jumping to complex distributed databases:

1. **Indexes & query tuning** (`EXPLAIN ANALYZE`, eliminate N+1, keyset pagination, cover hot predicates).
2. **Connection pooling** (PgBouncer transaction pooling for PostgreSQL, ProxySQL for MySQL—PHP/serverless fleets easily exhaust DB `max_connections`).
3. **Read replicas** (route analytics/dashboards/reports to replicas; keep read-your-own-writes flows and transactions on primary; monitor replication lag).
4. **Vertical hardware scaling** (fast NVMe IOPS, RAM to fit active working set in buffer pool).
5. **Declarative table partitioning** (time-series logs, outbox, audit trails—enables instant partition drops instead of vacuum-heavy `DELETE`).
6. **Application-level sharding / multi-region cells** (shard by `tenant_id` only after steps 1–5 are genuinely saturated).

---

## 6. Backpressure, Timeouts & Circuit Breakers

- Set explicit **connect + read timeouts** on every outbound HTTP, DB, and Redis call—infinite waits convert slow dependencies into full thread/FPM pool exhaustion.
- Enforce **bounded retries** (retry only idempotent calls, with exponential backoff + jitter + retry budget cap).
- Wrap flaky downstream dependencies in **circuit breakers** (open after sustained failure threshold, fail fast with graceful degradation/fallback, half-open probe to recover).
- Use **bulkheads** (separate FPM/worker pools for slow PDF/CSV exports vs fast checkout/API traffic).

---

## 7. Capacity Planning & Load Testing

- Test with **k6** or **Locust** against a staging environment matching production topology/ratios before major launches, traffic campaigns, or architectural changes.
- Exercise realistic traffic mixes (reads + writes + auth + spikes + soak tests over hours to detect memory leaks and connection creep)—never benchmark a single cached `GET /health` endpoint.
- Establish concrete saturation limits ("current pool sustains 1,200 RPS at P99 < 250ms; bottleneck flips to primary DB CPU at 1,650 RPS").
