# React Native Advanced: Profiling, Rendering & Startup Playbook

> **Purpose:** Hands-on React Native performance playbook for Hermes bytecode/TTI, Fabric/Reanimated 60/120fps animations, FlashList virtualization, image decoding memory, bundle-size auditing, and release-mode profiling workflows.  
> **Companions:** [../../performance/react-native-perf.md](../../performance/react-native-perf.md) (KPI budgets, metrics & CI governance), [../native-modules.md](../native-modules.md), [maps.md](./maps.md).

---

## 1. Golden Rule of Mobile Profiling

**Never measure or optimize performance in `__DEV__` mode.** JS dev bundles, React strict checks, DevTools sockets, and unoptimized Hermes/Metro flags inflate timings by 5–10×. Profile **release** or **profileable release** builds on a **mid/low-tier physical Android device** (e.g., 4 GB RAM, Snapdragon 6-series) — simulators hide thermal throttling, GC pauses, and overdraw.

---

## 2. Startup Time (TTI / Cold Start) Playbook

1. **Hermes Enabled + Precompiled Bytecode (`.hbc`):** Default on modern RN; verify `hermesEnabled=true` and confirm bytecode compilation runs in release tasks.
2. **Metro `inlineRequires: true`:** Defers parsing/evaluating module bodies until first use (routinely cuts cold start 20–40%). Audit top-level side effects when enabled.
3. **Eliminate Synchronous Boot Bloat:**
   - Do **not** synchronously read giant JSON fixtures, 15 locales, or full SQLite tables before rendering Frame 1.
   - Defer analytics/SDK initialization (non-crash-critical) via `InteractionManager.runAfterInteractions` or lazy dynamic `import()`.
4. **Keep Splash Screen Crisp:** Hide native splash immediately after auth status + initial theme resolve (`fallbackToCacheTimeout: 0` on EAS Update so OTA never stalls cold launch).
5. **Audit Bundle Size:** Run `npx react-native-bundle-visualizer` or `npx source-map-explorer` before major releases; replace heavy libs (`moment` → `date-fns`/`dayjs`, full `lodash` → targeted imports, large inline SVGs → optimized vector drawables/PNGs where appropriate).

---

## 3. Lists & Virtualization (`FlashList` vs `FlatList`)

For feeds, catalogs, chats, or logs exceeding **~30 complex rows**, prefer **`@shopify/flash-list`**:
- Set accurate `estimatedItemSize` (measure median item height on device — wildly wrong estimates hurt scroll FPS).
- Supply **`getItemType`** for heterogeneous lists (headers, banners, photo cards, text rows) so FlashList recycles like-for-like views without remounting native subtrees.
- **Zero `key` props on recycled cell subtrees** tied to `item.id` (breaks recycling) and **never use inline anonymous objects/functions** (`style={{ padding: 8 }}`) on hot cells.
- Avoid `useState` inside recycled cells unless reset explicitly when `item.id` changes.
- Keep `nestedScrollEnabled` / nested vertical `ScrollView` + `FlatList` combinations banned (destroys virtualization and renders all rows at once).

---

## 4. Animations & Gesture Smoothness (60 / 120fps)

- Drive **all** gestures and animations on the **UI thread** using `react-native-reanimated` worklets + `react-native-gesture-handler`. Never animate via `setState`, `requestAnimationFrame` on JS thread, or `LayoutAnimation` in complex dynamic lists.
- Animate **GPU-composited properties only:** `transform` (`translateX/Y`, `scale`, `rotate`) and `opacity`. Avoid animating `width`, `height`, `padding`, `margin`, or `borderRadius` on large view trees (triggers C++/Yoga relayout every frame).
- Offload heavy particle/chart/canvas visuals to **`@shopify/react-native-skia`** instead of piling 500 SVG DOM nodes.
- Respect `useReducedMotion()` (see [../theming.md](../theming.md)).

---

## 5. Images, Memory Leaks & Leak Hunting

- Use **`expo-image`** (backed by SDWebImage on iOS & Glide on Android) or `react-native-fast-image` over raw `<Image>` for feeds: disk/memory caching, `recyclingKey={item.id}`, BlurHash/ThumbHash placeholders, `contentFit`, and automatic downsampling.
- **Never decode 4000×3000 photos into 80×80 thumbnails.** Request resized CDN variants matching pixel density (`width * PixelRatio.get()`) — an uncompressed 12 MP RGBA bitmap costs **~48 MB** of RAM!
- Clean up every `AppState`, `NetInfo`, `Linking`, `Keyboard`, WebSocket, interval, and Reanimated shared-value listener on unmount.
- On Android, diagnose memory growth and OOMs with **Android Studio Memory Profiler** (Java/Kotlin Heap + Native Graphics/Bitmap allocations); on iOS, use **Xcode Instruments → Leaks & Allocations** and **VM Tracker**.

---

## 6. Profiling Toolkit

- **JS/React Render Flamegraph:** React DevTools Profiler (`Flashlight` / `why-did-you-render` in dev) — eliminate unnecessary parent re-renders and unstable Context values.
- **FPS / Dropped Frames / Startup Benchmark (Android):** **`@perf-profiler/profiler` (Flashlight)** — automated release-APK CPU/RAM/FPS scoring in CI.
- **Native CPU / Main-Thread Stalls:** Xcode Instruments *Time Profiler* (iOS) and Perfetto / Android Studio *System Trace* (Android) to verify whether frame drops stem from JS thread, UI thread, or GPU overdraw.
- For quantitative latency, FPS, memory, and bundle KPI budgets, see [../../performance/react-native-perf.md](../../performance/react-native-perf.md).
