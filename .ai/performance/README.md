# Performance Engineering Hub

> **Purpose:** Canonical performance budgets, measurement methodology, and domain-specific tuning playbooks spanning Web, React 19, Node.js, PHP-FPM, Databases, Multi-Tier Caching, React Native, Three.js/WebGL, and Load Testing.  
> **Companions:** [../../AGENTS.md](../../AGENTS.md), [../rules/performance.md](../rules/performance.md), [../memory/project-standards.md](../memory/project-standards.md).

---

## 1. Universal Performance Engineering Principles

1. **Measure before optimizing.** Every optimization requires a baseline profile (flamegraph, `EXPLAIN ANALYZE`, Web Vitals RUM p75, or k6 run) and a post-change comparison under identical load. Never "optimize" blindly.
2. **Optimize P75/P95/P99, never averages.** Means hide catastrophic tail latency impacting power users and revenue-critical checkout paths.
3. **Eliminate work before making work faster.** Removing an N+1 query, redundant JS bundle, or unbounded render delivers 10–100× gains over micro-optimizing a loop.
4. **Enforce budgets automatically in CI.** Performance regresses silently without hard gates (Lighthouse CI, bundle size checks, query-plan assertions, k6 thresholds).
5. **Respect real user constraints.** Test web on mid-tier Android + throttled 4G; test mobile on 4 GB RAM Android release builds; test DBs on production-scale row counts (not 50 seed rows).

---

## 2. Navigation Index

| Domain | Spec | Primary KPIs |
|---|---|---|
| **Core Web Vitals** | [web-vitals.md](./web-vitals.md) | `LCP <= 2.5s`, `INP <= 200ms`, `CLS <= 0.1`, `TTFB <= 800ms` |
| **React 19 Rendering** | [react-rendering.md](./react-rendering.md) | Render commit time, React Compiler, Server Components, bundle JS |
| **Node.js & API Latency** | [nodejs-api.md](./nodejs-api.md) | Event loop lag `< 20ms`, API P95 `< 200ms`, P99 `< 500ms`, RSS stability |
| **PHP-FPM & OPcache** | [php-fpm.md](./php-fpm.md) | `pm.max_children` sizing, OPcache hit `>= 99%`, JIT, zero slowlog stalls |
| **Database Query Tuning** | [database-tuning.md](./database-tuning.md) | `EXPLAIN ANALYZE`, index design, N+1 elimination, connection pooling |
| **Multi-Tier Caching** | [caching-strategies.md](./caching-strategies.md) | CDN/Edge, HTTP ETag/SWR, Redis hit ratio, stampede protection |
| **React Native FPS & Memory** | [react-native-perf.md](./react-native-perf.md) | Cold start `< 2s` P75, 60/120fps, 0 frozen frames, RAM ceiling |
| **Three.js / WebGL / R3F** | [threejs-webgl-perf.md](./threejs-webgl-perf.md) | Draw calls `< 100`, triangles `< 500k`, VRAM budget, zero leak disposal |
| **k6 & Load Testing** | [load-testing.md](./load-testing.md) | Smoke, load, stress, spike, soak profiles & CI SLO thresholds |

---

## 3. Master Release Budget Summary

| Surface | Budget Floor (Good) | Fail / Escalate Trigger |
|---|---|---|
| Web LCP (p75 RUM) | `<= 2.5s` (target `<= 1.8s`) | `> 4.0s` |
| Web INP (p75 RUM) | `<= 200ms` (target `<= 120ms`) | `> 500ms` |
| Web CLS (p75 RUM) | `<= 0.10` (target `<= 0.05`) | `> 0.25` |
| Critical API `GET` latency | P95 `< 200ms`, P99 `< 500ms` | P99 `> 1.5s` |
| Critical API `POST` mutation | P95 `< 400ms`, P99 `< 1.0s` | P99 `> 2.5s` |
| Error rate under peak load | `< 0.1%` | `>= 1.0%` |
| DB query execution (OLTP) | P95 `< 20ms`, zero unintended seq scans > 10k rows | Query `> 250ms` in hot path |
| Mobile cold start (mid-tier Android) | P75 `< 2.0s` | `> 5.0s` (Play Vital bad threshold) |
| 3D viewport (desktop / mobile) | 60fps desktop / >= 30fps mobile | Sustained `< 24fps` or context loss |

---

## 4. Standard Triage Loop

```text
1. Symptom & Scope  ──► Identify exact percentile, route, device tier, tenant, and time window
2. Isolate Layer    ──► Browser Main Thread vs Network/CDN vs App CPU/GC vs DB vs External API
3. Capture Proof    ──► Trace / Flamegraph / EXPLAIN ANALYZE / Heap Snapshot / k6 JSON
4. Fix Root Cause   ──► Smallest surgical change removing the dominant bottleneck
5. Verify & Lock    ──► Before/after benchmark + add regression test / CI budget threshold
```
