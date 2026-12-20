# Performance: Multi-Tier Caching Strategies & Invalidation

> **Purpose:** Production caching architecture across Browser/CDN/Edge, HTTP conditional caching (`ETag` / `SWR`), application Redis clusters, tenant isolation invariants, stampede prevention, and safe invalidation patterns.  
> **Companions:** [web-vitals.md](./web-vitals.md), [database-tuning.md](./database-tuning.md), [nodejs-api.md](./nodejs-api.md), [php-fpm.md](./php-fpm.md).

---

## 1. Multi-Tier Cache Hierarchy

Always serve reads from the **closest safe layer** to the user:

```text
1. Client Memory / TanStack Query     (0ms, per-user/tab, short staleTime)
2. Browser HTTP Cache                 (0–5ms, immutable hashed assets & public media)
3. CDN / Edge (Cloudflare/CloudFront) (10–40ms, public HTML, images, unauthenticated GETs)
4. App Local LRU (bounded, tiny)      (0.1ms, ultra-hot immutable config/feature flags)
5. Distributed Redis 7+               (1–3ms, shared computed views, sessions, rate limits)
6. Database Read Replica / Primary    (5–50ms, authoritative source of truth)
```

---

## 2. HTTP & CDN Cache-Control Standards

| Asset / Response Class | Header Standard |
|---|---|
| Hashed static JS/CSS/fonts (`/assets/app.8f3a1c.js`) | `Cache-Control: public, max-age=31536000, immutable` |
| Public API catalog / landing page (edge-safe) | `Cache-Control: public, s-maxage=60, stale-while-revalidate=300` |
| Private authenticated user/tenant API JSON | `Cache-Control: private, no-store` (or `private, max-age=0, must-revalidate` + `ETag` if conditional `304` desired) |
| Auth/payment/PII/CSRF responses | `Cache-Control: no-store` + `Pragma: no-cache` (**never** CDN-cacheable!) |

- **Critical Security Rule:** Always include proper `Vary` headers (e.g., `Vary: Accept-Encoding, Accept-Language`) when content varies. Never set `public` or `s-maxage` on any endpoint reading `Authorization` or `Cookie` headers unless strictly isolated at the edge! Web Cache Poisoning / cross-user data leaks are **P0 blockers**.

---

## 3. Redis Key Design & Multi-Tenant Isolation

Every Redis cache key **must** be namespaced, versioned, and tenant-scoped:

```text
<env>:<service>:v<schemaVer>:tenant:<tenantId>:<entity>:<id>
Example: prod:billing:v2:tenant:t_01J9XYZ:invoice_summary:2026-12
```

- **Prefix with `v<schemaVer>`** so breaking DTO deployments never deserialize stale incompatible shapes from older pods (`prod:billing:v1:...` → `v2`).
- **Always set an explicit TTL** (with random **±10–15% jitter** to prevent simultaneous mass-expiration avalanches). Never fill Redis with immortal keys lacking eviction policy (`maxmemory-policy allkeys-lru` for pure cache instances; keep queues/locks on a **separate `noeviction` Redis DB/instance** so job queues are never silently evicted!).
- **Do not use `KEYS *` in production** (blocks single-threaded Redis!). Use `SCAN` with bounded `COUNT` for operational inspection only.

---

## 4. Cache Stampede (Thundering Herd) Prevention

When a high-traffic key expires (e.g., homepage pricing/catalog), 500 concurrent requests can slam the database simultaneously:

1. **Single-Flight / Distributed Lock Coalescing:** One worker acquires a short-lived Redis lock (`SET lock:<key> <token> NX PX 3000`), recomputes from DB, writes cache, and releases lock; concurrent readers briefly wait or serve stale.
2. **Stale-While-Revalidate (Soft TTL):** Store `{ data, softExpireAt }` with a longer hard Redis TTL (`2×–5×` soft TTL). First request past `softExpireAt` triggers **async background refresh** while returning stale data instantly.
3. **Probabilistic Early Expiration (XFetch):** Recompute slightly before expiration under high QPS.
4. **Negative Caching:** Cache `"not found"` / empty results with a **short TTL (15–60s)** to neutralize cache-penetration attacks querying random nonexistent IDs.

---

## 5. Cache Invalidation Patterns

| Pattern | Fit | Risk / Rule |
|---|---|---|
| **TTL + Event-Driven Delete (Cache-Aside)** | Default for most SaaS CRUD | Write DB first → delete cache key (never write stale read back after delete); short TTL heals rare races |
| **Tag / Version-Key Invalidation** | Lists/dashboards aggregating multiple records | Bump tenant version counter (`v:tenant:123:orders = 42` embedded in list keys) → O(1) instant invalidation without `SCAN` |
| **Write-Through** | Read-heavy config/session metadata | Guarantees freshness on update; adds write latency |

- **Never cache authoritative balances, inventory deductions, permission revocations, or password checks indefinitely.** Keep auth/RBAC revocation checks either uncached, short-lived (<= 60s), or explicitly invalidated on mutation.
- **Target Redis Hit Ratio:** `>= 85–95%` for cached read paths; monitor hit ratio, evicted keys, memory fragmentation, and `latency` slowlog.
