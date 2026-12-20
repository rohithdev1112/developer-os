# Caching Strategy & Redis Engineering Standard

> **Scope:** Cache-aside, invalidation discipline, stampede protection, tenant-scoped keys, negative caching, HTTP ETag caching, and Redis operational limits.  
> **Companion Specs:** [multi-tenancy.md](./multi-tenancy.md) · [rate-limiting.md](./rate-limiting.md) · [database-integration.md](./database-integration.md)

---

## 1. Cache Only What You Measure

Caching adds consistency bugs, operational complexity, and silent stale-data failures. Optimize indexes, eliminate N+1 queries, and paginate properly **first**. Introduce caching when profiling proves high read amplification, expensive computed aggregations, or tight third-party rate limits.

**Never cache in shared Redis:**
- Un-scoped tenant records (always prefix `t:{tenantId}:`).
- Raw auth credentials, plaintext API keys, or sensitive PII without compliance review & encryption.
- Authoritative financial balances used for debits/refunds (read primary DB with lock!).

---

## 2. Deterministic Tenant-Scoped Key Schema

Centralize key construction in a single module — forbid ad-hoc string templates across services:

```ts
export const CacheKey = {
  tenantSettings: (tenantId: string) => `t:${tenantId}:settings:v1`,
  userPermissions: (tenantId: string, userId: string, permVer: number) =>
    `t:${tenantId}:authz:${userId}:v${permVer}`,
  publicSitePage: (tenantId: string, slug: string) => `t:${tenantId}:site:page:${slug}:v1`,
  exchangeRate: (base: string, quote: string, day: string) => `g:fx:${day}:${base}:${quote}:v1`,
} as const;
```

Rules:
- Include schema version (`:v1`) so deploys with altered DTO shapes never deserialize incompatible JSON — bump to `:v2` instead of running destructive `FLUSHALL`.
- **Every** cache entry must set a TTL (no immortal cache keys leaking memory).
- Apply **TTL jitter** (`±10%`) to prevent synchronized mass-expiration ("thundering herd") after batch warm-ups.

---

## 3. Caching Patterns & Stampede Protection

### Cache-Aside with Single-Flight / Distributed Lock
When a hot key expires under 1,000 req/s, naive cache-aside fires 1,000 identical DB queries simultaneously. Protect hot keys using:
1. **In-process single-flight map** (`Promise` coalescing per pod).
2. **Short Redis mutex** (`SET lock:{key} {token} NX PX 3000`) with jittered wait + stale-while-revalidate (serve slightly stale value while one worker refreshes).

### Negative Caching
Cache confirmed `null` / "not found" lookups for high-frequency bot targets (e.g., unknown subdomains, invalid slugs) using a **short TTL (15–60s)** and an explicit sentinel object (`{ "__missing": true }`). Prevents DB penetration attacks.

### Invalidation Discipline
- **Prefer version-key / generation bump** over expensive `KEYS *` / `SCAN` pattern deletes. (**Never** run `KEYS *` in production Redis — it blocks the single thread!)
- Invalidate **after DB transaction commits** (never inside the transaction before commit, or another reader re-caches the old value before commit completes).
- For multi-instance L1 in-memory caches (`lru-cache`), keep TTL very short (e.g., 5–30s) or broadcast invalidation events via Redis Pub/Sub.

---

## 4. Redis Operational Hardening

- **Separate workloads:** Keep **cache** (`maxmemory-policy allkeys-lru`, ephemeral) separate from **queues/locks/rate-limits** (`maxmemory-policy noeviction`, AOF persistence enabled). If BullMQ shares an `allkeys-lru` cache instance, Redis silently evicts queued jobs under memory pressure!
- Enable TLS + ACL/AUTH + private VPC networking (never expose port `6379` publicly).
- Cap payload size per key (`<= 64 KB` target; compress or split huge lists). Never store multi-megabyte JSON blobs that stall Redis's single-threaded event loop.
- Always set `commandTimeout`, `connectTimeout`, and graceful fallback behavior (`enableOfflineQueue: false` for cache clients so API requests fail fast to DB instead of piling up unbounded promises during a Redis outage).

---

## 5. HTTP Caching & Conditional Requests

- Private authenticated API responses: `Cache-Control: private, no-store` for sensitive/financial data, or `private, max-age=0, must-revalidate` paired with strong `ETag` for fast `304 Not Modified`.
- Public immutable assets (fingerprinted JS/CSS/images): `public, max-age=31536000, immutable`.
- Public CDN-cacheable marketing/CMS endpoints: `public, s-maxage=300, stale-while-revalidate=600` — **never** emit `Set-Cookie` or mix per-user PII into CDN-cached responses; set `Vary` accurately.

---

## 6. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| Cache stampede crushes DB on TTL expiry | Single-flight + Redis mutex + `±10%` TTL jitter + stale-while-revalidate. |
| BullMQ jobs evicted under memory pressure | Separate Redis instance/policy: `noeviction` for queues, `allkeys-lru` for cache. |
| Cross-tenant data served from cache | Mandatory `t:{tenantId}:` key builder + automated isolation tests. |
| Schema change crashes JSON parser | Embed `:v1` version suffix in every cache key; bump on DTO breaking changes. |
| `KEYS *` stalls Redis in prod | Use key versioning or bounded `SCAN` in maintenance scripts only. |
| Stale cache after DB write race | Invalidate strictly post-commit; short TTL safety net. |
