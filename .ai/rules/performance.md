# Rule: Performance Engineering & Budgets

> **Scope:** Frontend Web Vitals, Backend APIs, Databases, React Native, PHP, and WebGL/3D.  
> **Principle:** Measure before optimizing; enforce hard budgets at build/CI time so regressions never ship silently.

---

## 1. Non-Negotiable Performance Budgets

| Surface | Metric | Budget Target | Red Line (Block Release) |
|---|---|---|---|
| Web (Landing / Marketing) | LCP (p75 mobile) | `<= 2.0s` | `> 2.5s` |
| Web (All pages) | INP (p75) | `<= 150ms` | `> 200ms` |
| Web (All pages) | CLS (p75) | `<= 0.05` | `> 0.1` |
| Web initial route | JS bundle (gzipped) | `<= 180KB` | `> 300KB` (excl. lazy 3D/editors) |
| Backend REST API (read) | p95 latency | `<= 150ms` | `> 500ms` |
| Backend REST API (write) | p95 latency | `<= 300ms` | `> 1000ms` |
| Database hot query | Execution time | `<= 20ms` | `> 100ms` (seq scan > 10k rows) |
| Mobile (RN) | Frame rate (lists/gestures) | 60fps sustained | `< 50fps` or visible JS jank |
| 3D / WebGL | Frame rate / draw calls | 60fps desktop, 30–60fps mobile | `< 30fps` or `> 200` draw calls |

---

## 2. Layer-Specific Rules (`MUST`)

### Frontend / Next.js
- Lazy-load heavy client-only modules (`next/dynamic` or `React.lazy`): charts, rich-text editors, PDF viewers, 3D canvases, map libraries.
- Avoid barrel imports from large libraries that defeat tree-shaking (import specific modules/icons).
- Preload only the LCP hero image (`priority` / `fetchPriority="high"`); lazy-load below-the-fold media.
- Virtualize large tables/lists (`@tanstack/react-virtual`) beyond ~100 rendered rows.
- Animate exclusively GPU-composited properties (`transform`, `opacity`).

### Backend / Node / PHP
- **Kill N+1 queries and request waterfalls:** Batch fetches, join relations, parallelize independent I/O with bounded concurrency.
- **Cache intentionally:** Cache hot read-heavy non-volatile data in Redis with explicit TTL + jitter + tenant-scoped keys (`t:${tenantId}:${key}`) and clear invalidation on write. Never cache private data without tenant/user scope.
- **Pagination & streaming:** Stream large CSV/PDF/JSON exports instead of loading entire result sets into RAM.
- **Compression & HTTP/2+:** Enable Brotli/Gzip at the reverse proxy/CDN layer (skip already-compressed images/archives).
- **Connection pooling:** Reuse singleton DB/Redis/HTTP keep-alive clients; size pools to match DB `max_connections / replica_count`.

---

## 3. Anti-Patterns (`MUST NOT`)
- Guessing bottlenecks without flamegraphs, React Profiler, Lighthouse/WebPageTest, or `EXPLAIN (ANALYZE, BUFFERS)`.
- Adding Redis caching to hide an unindexed SQL query or N+1 bug.
- Keeping unbounded in-memory `Map`/array caches inside Node/PHP processes (memory leak + cross-replica inconsistency).
- Running synchronous telemetry/email/webhook calls inline on user-facing request paths.

---

## 4. Verification Gate
- Lighthouse CI / bundle-analyzer check on frontend PRs.
- `EXPLAIN (ANALYZE, BUFFERS)` captured for new complex SQL queries or reporting endpoints.
- Load test (`k6` / `autocannon`) run before launching high-traffic endpoints or batch billing runs.
