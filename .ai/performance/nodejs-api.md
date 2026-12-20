# Performance: Node.js Event Loop & API Latency Engineering

> **Purpose:** Production Node.js (22+ LTS) performance tuning covering event-loop hygiene, Fastify/Express latency optimization, streaming I/O, worker threads, memory/GC leak detection, HTTP keep-alive/pooling, and structured observability.  
> **Companions:** [database-tuning.md](./database-tuning.md), [caching-strategies.md](./caching-strategies.md), [load-testing.md](./load-testing.md).

---

## 1. SLO Targets & Golden Rule

- **Event-loop lag (p99):** `< 20ms` (alert `> 50ms`, page `> 150ms`).
- **API Latency:** Health/cache hit P95 `< 30ms`; standard CRUD `GET` P95 `< 200ms` / P99 `< 500ms`; transactional `POST` P95 `< 400ms`.
- **Golden Rule:** Node.js excels at high-concurrency **async I/O**, not CPU blocking. A single `50ms` synchronous block freezes **every** concurrent request on that worker process.

---

## 2. Event-Loop Blocking Anti-Patterns & Fixes

| Anti-Pattern | Symptom | Fix |
|---|---|---|
| `JSON.parse` / `JSON.stringify` on multi-MB payloads | Periodic p99 spikes | Paginate strictly; stream NDJSON/JSON (`stream-json`); limit body size (`1mb` default) |
| Sync crypto / password hashing (`bcrypt.hashSync`, `pbkdf2Sync`) | Total request pile-up | Async `argon2` / `bcrypt.hash` / `crypto.scrypt` (runs on libuv threadpool or worker) |
| Catastrophic backtracking regex (ReDoS) | 100% CPU lock from crafted input | Bound input length + audit regexes (`safe-regex2`) or use RE2 |
| `fs.readFileSync` / `child_process.execSync` on request path | Sudden latency cliff | Async `fs/promises` + streams; move exports/PDFs to background queue (BullMQ) |
| Heavy CSV/Excel/PDF/image transforms in HTTP handler | High heap + GC stop-the-world | Offload to `worker_threads` (Piscina pool) or dedicated async job worker |
| Unbounded `Promise.all` over 5,000 items | Connection pool & downstream exhaustion | Bounded concurrency (`p-limit(10)` or batch DB query `WHERE id = ANY($1)`) |

---

## 3. Outbound HTTP, Pooling & Streaming

- **Reuse HTTP connections (Keep-Alive):** Native `fetch` (`undici`) pools connections by default; configure explicit timeouts (`AbortSignal.timeout(5_000)`), max connections, and circuit breakers on external dependencies. Never open fresh unpooled TCP/TLS handshakes per request.
- **Tune `UV_THREADPOOL_SIZE`:** Default is `4`. If doing concurrent DNS lookups, `fs`, `zlib`, or `crypto` work, benchmark raising to `8–16` (still bounded relative to CPU cores).
- **Stream large downloads/uploads:** Never `res.send(await readWholeFile())` for 50 MB CSVs/PDFs — pipe streams with backpressure (`pipeline` from `node:stream/promises`).
- **Response compression:** Terminate gzip/Brotli at **Nginx/Cloudflare/ALB** rather than burning Node.js CPU on every response; if compressing inside Node, skip payloads `< 1 KB` and already-compressed binary formats (PNG/JPEG/PDF/ZIP).

---

## 4. V8 Memory Management & Leak Hunting

- **Never keep unbounded in-memory caches or Maps** keyed by user/request/session IDs. Always use bounded LRU caches (`lru-cache` with explicit `max` / `ttl` / `maxSize`) or external Redis.
- **Always remove EventEmitter listeners** and clear `setInterval` / `setTimeout` handles on shutdown/request abort.
- **Diagnose leaks empirically:** Compare two V8 heap snapshots (`node --inspect` or `v8.writeHeapSnapshot()` in staging under soak load) filtered by retained delta (`Objects allocated between Snapshot 1 and 2`).
- **Graceful shutdown + keep-alive alignment:** Set Node `server.keepAliveTimeout` **higher** than your ALB/Nginx idle timeout (e.g., ALB 60s → Node `65_000ms`, `headersTimeout: 66_000ms`) to eliminate mysterious intermittent `502 Bad Gateway` race errors!

---

## 5. Observability Instrumentation

Export via OpenTelemetry / `prom-client`:
- `perf_hooks.monitorEventLoopDelay({ resolution: 20 })` → p50/p95/p99 histogram.
- Active handles / heap used / heap limit / RSS / GC pause duration.
- HTTP route latency histogram (**low-cardinality route templates** like `/api/v1/orders/:id`, never raw UUID paths).
- Outbound dependency latency + DB pool wait count (`waitingCount`).

---

## 6. Scaling Strategy

- Run **1 Node.js process per vCPU** (via Kubernetes replicas/containers — avoid complex in-container PM2 clustering inside K8s where orchestrator handles restarts/probes cleanly).
- Measure single-pod saturation RPS with k6 (see [load-testing.md](./load-testing.md)) **before** tuning HPA autoscaling CPU/RPS thresholds.
