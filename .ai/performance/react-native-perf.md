# Performance: React Native FPS, Startup, Memory & CI Budgets

> **Purpose:** Quantitative performance KPIs, device-tier budgets, rendering/memory governance, and automated CI regression gating for React Native (Hermes + New Architecture) apps.  
> **Companions:** [../react-native/advanced/performance.md](../react-native/advanced/performance.md) (hands-on profiling & FlashList/Reanimated/image tactics), [README.md](./README.md), [load-testing.md](./load-testing.md).

---

## 1. Reference Benchmark Hardware

Measure release builds strictly on representative real devices — **not** M-series iOS Simulators or high-end developer flagships:

- **Android Baseline (Critical):** Mid/low-tier physical device (4 GB RAM, Snapdragon 6-series / equivalent, 60Hz screen).
- **Android High:** Modern 120Hz ProMotion/LTPO flagship (verify 120fps gesture stability).
- **iOS Baseline:** 3–4 year old device (e.g., iPhone 12/13) running minimum supported iOS version.

---

## 2. Quantitative Mobile Performance Budgets

| Metric | Target (Good) | Warning | CI / Release Blocker |
|---|---|---|---|
| **Cold Start TTI (Android baseline)** | `< 2.0s` (P75) | `2.0–3.5s` | `> 5.0s` (Play Vital bad threshold) |
| **Warm Start (foreground resume)** | `< 500ms` | `500ms–1.0s` | `> 1.5s` |
| **Scroll FPS (FlashList w/ images)** | `>= 58fps` (60Hz) / `>= 110fps` (120Hz) | `50–57fps` | `< 45fps` sustained |
| **Gesture / Navigation Transitions** | `>= 58fps`, 0 dropped bursts | Minor 1–2 frame hitch | Noticeable >100ms stall |
| **Frozen Frames (> 700ms)** | `0%` | `0.05%` | `>= 0.1%` (Play Vital trigger) |
| **Idle Resident Memory (Android)** | `< 180 MB` | `180–280 MB` | `> 350 MB` or monotonic growth |
| **ANR Rate (28-day Play Vitals)** | `< 0.20%` | `0.20–0.46%` | `>= 0.47%` |
| **Crash-Free Sessions** | `>= 99.7%` | `99.5–99.7%` | `< 99.5%` |
| **Download Size (AAB / IPA)** | `< 25–35 MB` baseline | `35–60 MB` | `> 100 MB` without justification |
| **JS/Hermes Bundle Size (gzipped)** | `< 1.8 MB` core app | `1.8–3.0 MB` | Unexplained `+15%` PR regression |

---

## 3. Hermes Bytecode & Runtime Governance

- Confirm **Hermes bytecode (`hbc`)** is enabled on both iOS and Android release builds (improves cold-start parse time dramatically over JSC and lowers RAM footprint).
- Monitor **Hermes GC pause frequency** inside Systrace/Perfetto: heavy short-lived allocations inside scroll handlers or `renderItem` trigger GC stutters on 4 GB devices.
- Avoid deep JSON cloning (`JSON.parse(JSON.stringify(x))`) in hot loops; keep `structuredClone` or targeted shallow copies limited to small structures.
- Enforce `inlineRequires: true` in Metro (see [../react-native/cli.md](../react-native/cli.md)) and lazy-import heavy secondary screens/modules (PDF, charts, barcode scanner).

---

## 4. Memory Budget Discipline (Top OOM Causes)

1. **Unbounded decoded bitmaps:** Always serve CDN-resized dimensions matching displayed layout × `PixelRatio.get()`. Evict large cached images under OS memory warnings.
2. **Retained navigation trees:** Avoid keeping 20+ heavy screens mounted inside deep stacks or nested tabs with `unmountOnBlur: false`; enable `freezeOnBlur: true`.
3. **Forgotten native listeners:** Audit `useEffect` cleanups for `AppState`, `Keyboard`, `NetInfo`, WebSockets, BLE scans, and location watchers.
4. **Heavy base64 strings in JS state:** Keep camera captures, documents, and audio strictly as `file://` URIs in app cache directory; delete after upload.

---

## 5. Automated CI Performance Regression Checks

- **Bundle Size Gate:** Run `react-native bundle` for Android release on every PR touching `package.json`; comment delta % vs `main` and fail if bundle spikes > `+10%` unapproved.
- **Release Benchmark (Nightly / Pre-Release):** Execute **Flashlight (`@perf-profiler/profiler`)** + Maestro scroll/navigation scenario on an attached CI Android device or cloud farm, tracking CPU %, RAM MB, FPS, and startup time over time.
- **Production RUM:** Capture custom Sentry Mobile TTFD (Time to Full Display) and TTID (Time to Initial Display) spans on the top 5 business-critical screens.
- For step-by-step profiling tools, FlashList configuration, Reanimated worklet rules, and image optimization recipes, see [../react-native/advanced/performance.md](../react-native/advanced/performance.md).
