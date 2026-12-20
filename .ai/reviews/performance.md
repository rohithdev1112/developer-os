# Performance Review Rubric

> **Purpose:** Identify latency, throughput, memory, database, frontend bundle, and GPU/frame-time regressions before they hit production.  
> **Rule:** Quantify impact (complexity `O(n^2)`, query count, payload bytes, allocation rate). Never optimize blindly without measurement or clear algorithmic proof.

---

## 1. Backend & API Performance

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Unbounded query/response (`SELECT *` with no `LIMIT`), loading entire table into RAM for export/aggregation | Verify mandatory max-capped cursor pagination (`<= 100`) or streaming cursor/chunked export |
| `BLOCKER` | `O(n^2)` nested loop over large user-controlled input causing CPU starvation / ReDoS regex backtracking | Trace worst-case input size; inspect regexes for nested quantifiers (`(a+)+`); verify input size limits |
| `HIGH` | N+1 query inside loop (`await repo.findById(item.id)` / lazy-loaded ORM relation in serialization) | Count SQL queries per list request; require JOIN, eager loading, or batched `WHERE id = ANY(...)` |
| `HIGH` | Synchronous heavy CPU work (PDF/image processing, large JSON/CSV parsing, Argon2 flooding) blocking Node.js event loop | Confirm worker threads / async job queue + concurrency cap + rate limit |
| `HIGH` | Holding DB connection/transaction across slow HTTP call, file upload, or sleep (pool exhaustion cascade) | Inspect transaction scopes; require external I/O outside transaction |
| `HIGH` | Cache stampede / missing TTL / unbounded in-memory `Map` leak per user or request | Verify TTL + jitter, single-flight/lock on hot keys, max size eviction (LRU), tenant-prefixed keys |
| `MEDIUM` | Deep `OFFSET N` pagination on large tables (`OFFSET 50000`) | Require keyset/cursor pagination indexed on `(tenant_id, sort_col, id)` |
| `MEDIUM` | Missing response compression, missing `ETag`/`Cache-Control` on immutable assets, or sequential `await` of independent I/O | Check `Promise.all` / `Promise.allSettled` (with bounded concurrency) and HTTP cache headers |
| `LOW` | Redundant serialization/deserialization or extra round-trip on hot read path | Inspect DTO mapping and multi-step queries |
| `NIT` | Minor allocation cleanup in cold startup/CLI code | Ignore unless hot path |

---

## 2. Database & Query Performance

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Full sequential scan on multi-million-row hot table from missing index or non-sargable predicate (`LOWER(col)`, `col::text`, leading `%wildcard`) | Require `EXPLAIN (ANALYZE, BUFFERS)` showing index/bitmap scan; functional/trigram index if justified |
| `HIGH` | Missing composite index matching `(tenant_id, equality_cols, order_by_col)` causing in-memory/disk filesort | Confirm index column order matches equality → range → sort |
| `HIGH` | Unbatched mass `UPDATE`/`DELETE` causing lock escalation, WAL spikes, autovacuum lag, or replication delay | Require chunked batches (`LIMIT 1000–5000`) with sleep/throttle |
| `MEDIUM` | Over-indexing low-selectivity columns or duplicate prefix indexes slowing writes | Compare new index against existing `pg_indexes` / `SHOW INDEX` |
| `MEDIUM` | Pool misconfiguration (no max pool size, zero idle/acquire timeout, serverless direct DB connections without PgBouncer/proxy) | Verify pool limits match DB `max_connections` budget |

---

## 3. Frontend & Core Web Vitals

| Severity | Defect Pattern | Verification Check |
|---|---|---|
| `BLOCKER` | Importing massive server/heavy library (`lodash` full, `moment`, `three`, chart/editor suite) eagerly into critical route client bundle | Inspect bundle analyzer / `next build` route JS size; require tree-shaking / dynamic import |
| `HIGH` | LCP regression: unoptimized hero image, missing priority/preload, client-only fetch waterfall blocking above-the-fold render | Confirm RSC/SSR data, `priority`/`fetchPriority="high"`, modern AVIF/WebP, explicit `width`/`height` |
| `HIGH` | CLS `>= 0.1`: images/ads/skeletons/fonts without reserved dimensions causing layout jump | Verify aspect ratio / fixed skeleton height / `next/font` `swap` |
| `HIGH` | INP `>= 200ms`: expensive synchronous render/filter/sort on every keystroke or global context re-rendering whole tree | Verify `useMemo`/debouncing/transition, selector subscriptions, virtualized tables/lists |
| `MEDIUM` | Layout-thrashing animations (`width`, `height`, `top`, `left`, `box-shadow` loops) instead of `transform`/`opacity` | Check CSS/Framer Motion keyframes |
| `MEDIUM` | Missing virtualization for >100-row tables/lists | Verify TanStack Virtual / `FlashList` / pagination |
| `LOW` | Redundant preconnects, oversized icon packs, uncached static fonts | Audit Network waterfall & font subsetting |

---

## 4. Verification Checks Required for Perf Claims

- [ ] Backend/API: p95/p99 latency + RPS under representative payload (k6 or benchmark snippet) — before vs after.
- [ ] Database: `EXPLAIN (ANALYZE, BUFFERS)` output on realistic cardinality (not 10-row dev table).
- [ ] Frontend: `next build` first-load JS delta + Lighthouse/Web Vitals (LCP `< 2.5s`, INP `< 200ms`, CLS `< 0.1`).
- [ ] Memory: Leak check for listeners, timers, caches, streams, and WebGL/GPU disposals.
- [ ] Correctness guard: Confirm optimization did **not** weaken tenant isolation, cache privacy, or durability guarantees.
