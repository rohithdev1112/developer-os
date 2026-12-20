# Performance Gates

> **Type:** Mandatory Performance & Scalability Gate Specification  
> **Base Contract:** [AGENTS.md](../../AGENTS.md) · [performance/README.md](../../.ai/performance/README.md) · [web-vitals.md](../../.ai/performance/web-vitals.md) · [database-tuning.md](../../.ai/performance/database-tuning.md)  
> **Companions:** [performance-web.md](../../checklists/performance-web.md) · [threejs-performance.md](../../checklists/threejs-performance.md) · [load-testing.md](../../.ai/performance/load-testing.md) · [performance review](../../.ai/reviews/performance.md)

---

## 1. Web & Frontend Performance Budgets

| Metric | Surface | Pass (Good) | Warning (Conditional) | Block (Poor) | Measurement Source |
|---|---|---|---|---|---|
| **LCP** (p75) | Public / App Web | `<= 2.5s` | `2.5–4.0s` | `> 4.0s` | RUM (`web-vitals`) + Lighthouse CI |
| **INP** (p75) | Interactive Web | `<= 200ms` | `200–500ms` | `> 500ms` | RUM (`web-vitals`) |
| **CLS** (p75) | All Web Routes | `<= 0.10` | `0.10–0.25` | `> 0.25` | RUM + Lighthouse CI |
| **TTFB** (p75) | SSR / Edge / HTML | `<= 800ms` | `800ms–1.8s` | `> 1.8s` | RUM + synthetic probe |
| **Initial JS (gzip)** | Landing / Marketing | `<= 150 KB` | `150–180 KB` | `> 180 KB` | Bundle analyzer / build gate |
| **Initial JS (gzip)** | SaaS App Shell | `<= 250 KB` | `250–300 KB` | `> 300 KB` | Bundle analyzer / build gate |
| **DOM Size** | Rendered Route | `< 1,500 nodes` | `1,500–2,000` | `> 2,000 nodes` | Lighthouse CI |
| **DOM Depth** | Rendered Route | `< 32 levels` | `32–40` | `> 40` | Lighthouse CI |
| **Long Tasks** | Main Thread | `<= 50ms` | `50–150ms` | `> 150ms` | DevTools / Performance API |

---

## 2. Backend, API & Database Budgets

| Metric | Endpoint Class | Pass Target | Warning | Block Threshold |
|---|---|---|---|---|
| **Latency p50** | Standard Read API | `<= 50ms` | `50–100ms` | `> 100ms` |
| **Latency p95** | Standard Read API | `<= 200ms` | `200–350ms` | `> 350ms` |
| **Latency p99** | Standard Read / Write API | `<= 500ms` | `500–1,000ms` | `> 1,000ms` |
| **Error Rate** | Under peak load test | `< 0.1%` | `0.1–0.5%` | `>= 0.5%` |
| **DB Queries / Request** | List / Detail API | `<= 5` (no N+1) | `6–10` | `> 10` or linear N+1 |
| **Query Execution** | Hot SQL Path (`EXPLAIN ANALYZE`) | `< 20ms`, index scan | `20–50ms` | `> 50ms` or seq scan on large table |
| **Memory Growth** | 30-min soak test | Flat / `< 5%` drift | `5–15%` drift | Monotonic leak / `> 15%` |
| **Connection Pool Utilization** | Peak load test | `< 75%` | `75–85%` | `> 85%` or pool exhaustion |
| **Payload Size** | JSON list endpoint | Paginated (max 100 items) | Uncompressed > 200 KB | Unbounded list response |

---

## 3. Mobile (React Native) & 3D (WebGL / R3F) Budgets

| Domain | Metric | Pass | Block | Reference |
|---|---|---|---|---|
| **React Native** | Cold Start TTI | `<= 2.0s` (mid-tier) | `> 3.5s` | [react-native-perf.md](../../.ai/performance/react-native-perf.md) |
| **React Native** | Frame Rate (Scroll / Nav) | `>= 58 fps` (JS + UI thread) | `< 50 fps` sustained | [react-native-perf.md](../../.ai/performance/react-native-perf.md) |
| **React Native** | List Virtualization | FlatList / FlashList required `> 20` items | Unvirtualized ScrollView map | [react-native-perf.md](../../.ai/performance/react-native-perf.md) |
| **3D / WebGL** | Frame Rate | `60 fps` desktop / `>= 30 fps` mobile | `< 30 fps` sustained | [threejs-webgl-perf.md](../../.ai/performance/threejs-webgl-perf.md) |
| **3D / WebGL** | Draw Calls | `<= 100` | `> 200` | [threejs-performance.md](../../checklists/threejs-performance.md) |
| **3D / WebGL** | Triangles | `<= 250k` desktop / `<= 100k` mobile | `> 500k` | [threejs-performance.md](../../checklists/threejs-performance.md) |
| **3D / WebGL** | DPR Cap | `Math.min(dpr, 2)` | Uncapped DPR | [threejs-performance.md](../../checklists/threejs-performance.md) |

---

## 4. Operational Performance Gate Checklist

### Frontend & Core Web Vitals `[HIGH]`

- [ ] LCP hero image uses `loading="eager"`, `fetchpriority="high"`, responsive `srcset`, and modern format (AVIF/WebP).
- [ ] Primary WOFF2 font subset preloaded; fallback metrics matched to prevent CLS.
- [ ] Intrinsic `width`/`height` or `aspect-ratio` reserved on all media, embeds, and dynamic banners.
- [ ] Animations restrict to GPU-composited properties (`transform`, `opacity`) only.
- [ ] Heavy routes, charts, editors, and 3D canvases code-split / lazy-loaded.
- [ ] Tables/lists `> 100` rows virtualized; expensive state updates wrapped in transitions or Web Workers.
- [ ] Third-party scripts deferred/idle-loaded and budgeted.
- [ ] Bundle size diff against base branch checked within budget.

### Backend, Caching & Database `[BLOCKER]`

- [ ] Zero N+1 queries inside loops; batch fetches / joins / dataloaders verified.
- [ ] All list endpoints use bounded pagination (cursor pagination for large datasets); zero unbounded `SELECT *`.
- [ ] New/modified hot queries verified with `EXPLAIN ANALYZE` against production-scale cardinality.
- [ ] Composite indexes cover tenant filter, FK joins, and sort predicates per [indexing.md](../../.ai/database/indexing.md).
- [ ] Caching headers/TTL/invalidation strategy verified without cross-tenant key collision per [caching-strategies.md](../../.ai/performance/caching-strategies.md).
- [ ] Node.js event-loop lag / PHP-FPM worker sizing validated per [nodejs-api.md](../../.ai/performance/nodejs-api.md) and [php-fpm.md](../../.ai/performance/php-fpm.md).
- [ ] Response compression (`br`/`gzip`) and HTTP keep-alive/pooling active.
- [ ] Expensive background tasks offloaded to queues with backpressure and timeouts.

### Load Testing & Observability `[HIGH]`

- [ ] Load/stress test executed against staging parity environment for major releases or hot-path changes per [load-testing.md](../../.ai/performance/load-testing.md) and [performance-load.md](../../.ai/testing/performance-load.md).
- [ ] Zero memory leaks or connection pool exhaustion observed during soak test.
- [ ] OpenTelemetry latency histograms, error rates, and saturation metrics emitted per [observability-otel.md](../../.ai/devops/observability-otel.md).
- [ ] SLO burn-rate alerts validated per [slo-alerting.md](../../.ai/devops/slo-alerting.md).

### Mobile & 3D Hygiene `[STANDARD]`

- [ ] 3D geometries, materials, textures, and render targets explicitly disposed on unmount; non-WebGL fallback verified.
- [ ] React Native release build profiled with Hermes enabled and JS/UI FPS verified on mid-tier hardware.

---

## 5. Pass / Conditional / Block Criteria

| Disposition | Criteria |
|---|---|
| **PASS** | All `[BLOCKER]` checks pass; Web Vitals, bundle, API latency, and DB query metrics inside Pass column |
| **CONDITIONAL** | Warning-tier metric only with `< 15%` regression vs baseline; remediation ticket assigned `<= 14 days`; zero N+1 or unbounded endpoints |
| **BLOCK** | Any Block-threshold breach, N+1 regression on hot path, unbounded query, memory leak, missing pagination, or failed load-test SLO |

---

## 6. Gate Evidence Record

| Field | Required Value |
|---|---|
| Commit SHA / Environment | Exact SHA + staging/prod profile |
| Lighthouse / Bundle Report | Initial JS (KB gzip), LCP, CLS, TBT |
| Load Test Summary | RPS, p50/p95/p99, error %, peak CPU/RAM/DB pool |
| `EXPLAIN ANALYZE` Artifacts | Attached for changed hot SQL paths |
| Disposition & Approver | `PASS` / `CONDITIONAL` / `BLOCK` + reviewer |
