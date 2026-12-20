# Profiling & Debugging Toolkit

Systematic performance engineering and root-cause debugging tools across backend, frontend, mobile, and 3D/WebGL stacks. Measure first — never optimize blindly.

---

## 1. Node.js / TypeScript Backend

| Tool | Use Case | Command / Workflow |
|---|---|---|
| **Node Inspector (`--inspect`)** | Breakpoints, CPU flamegraphs, heap snapshots | Attach via `.vscode/launch.json` (`9229`) or Chrome `chrome://inspect` |
| **Clinic.js (`doctor`, `flame`, `bubbleprof`)** | Event-loop lag, CPU bottlenecks, async I/O waits | `npx clinic doctor -- node dist/index.js` |
| **0x** | Interactive flamegraphs for hot JS paths | `npx 0x dist/index.js` (run under `autocannon` load) |
| **autocannon / k6** | HTTP throughput, p95/p99 latency, error rate under load | `k6 run load-test.js` (staging/local only) |
| **OpenTelemetry + Grafana Tempo/Jaeger** | Distributed tracing across API → DB → Queue | Correlate slow spans via `traceId` / `requestId` |

> **Never leave `--inspect` exposed on `0.0.0.0` in staging or production.** Bind exclusively to `127.0.0.1` or tunnel over SSH.

---

## 2. React & Next.js Frontend

| Tool | Use Case | Key Metrics / Checks |
|---|---|---|
| **React DevTools Profiler** | Unnecessary re-renders, slow commit phases | Enable "Highlight updates" & inspect flamegraph |
| **Chrome DevTools Performance & Network** | Main-thread long tasks (>50ms), waterfalls, CLS | Throttle CPU 4x + Slow 4G to simulate real mobile devices |
| **Lighthouse / PageSpeed Insights** | Core Web Vitals (`LCP ≤ 2.5s`, `INP ≤ 200ms`, `CLS ≤ 0.1`) | Run on production build (`pnpm build && pnpm start`), never dev mode |
| **`@next/bundle-analyzer`** | Client JS bundle bloat & accidental server-lib imports | Inspect duplicate packages & large barrel imports |
| **Playwright Trace Viewer** | Flaky E2E tests, DOM snapshots, network timing | `npx playwright show-trace trace.zip` |

---

## 3. PHP 8.3+ & Laravel

| Tool | Use Case | Notes |
|---|---|---|
| **Xdebug 3 (`mode=debug`)** | Step debugging (local & Docker port `9003`) | Use `start_with_request=trigger` so normal requests stay fast |
| **php-spx / Blackfire / Tideways** | Low-overhead CPU & memory profiling | Detect N+1 calls, serialization overhead, hydration bloat |
| **Laravel Pulse / Telescope** | Local request, query, job, and cache inspection | **Disable or strictly restrict Telescope in production** |
| **Clockwork / Debugbar** | Per-request SQL query count & timing | Flag any page executing unbounded queries in loops |

---

## 4. React Native (Expo & Bare CLI)

| Tool | Use Case | Notes |
|---|---|---|
| **React Native DevTools (Hermes)** | JS breakpoints, console, component tree, memory | Integrated with Metro / Expo SDK |
| **React Native Performance Monitor** | Live JS & UI thread FPS (target 60/120fps) | Watch for JS frame drops during scroll & gesture transitions |
| **Xcode Instruments / Android Studio Profiler** | Native memory leaks, GPU overdraw, cold-start time | Required before major store releases |
| **Maestro** | Deterministic E2E UI flows & visual regressions | YAML-based flows across iOS Simulator & Android Emulator |
| **Sentry** | Production crash symbolication & release health | Upload source maps/dSYMs automatically in release CI |

---

## 5. Three.js / React Three Fiber / WebGL

| Tool | Use Case | Target Budget |
|---|---|---|
| **Spector.js** | Capture WebGL frames, draw calls, shader compiles, textures | Audit redundant state changes & oversized textures |
| **r3f-perf / Stats.js** | Live draw calls, triangles, geometries, textures | Dispose geometries/materials/textures on unmount |
| **Chrome GPU Internals (`chrome://gpu`)** | Hardware vs software fallback verification | Test reduced DPR (`dpr={[1, 2]}`) and non-WebGL fallback |
| **`gltf-transform` (`inspect`)** | Audit GLB/GLTF mesh/texture weight before shipping | Compress textures (KTX2/WebP) & geometry (Draco/Meshopt) |

---

## 6. Debugging Protocol

1. **Reproduce reliably** with minimal input (failing test preferred).
2. **Isolate the layer** (UI state → network payload → auth/middleware → domain logic → DB query).
3. **Measure baseline** (latency, query count, allocations, FPS) before changing code.
4. **Fix root cause**, never symptoms (no arbitrary `setTimeout` hacks or swallowed errors).
5. **Add a regression test** proving the bug stays fixed.
