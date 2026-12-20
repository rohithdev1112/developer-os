# React Native Advanced: Maps, Geolocation & Clustering Architecture

> **Purpose:** Production engineering guide for `react-native-maps` / Mapbox (`@rnmapbox/maps`), API key restriction, marker clustering, viewport-bounded queries, background location battery discipline, and offline map considerations.  
> **Companions:** [permissions.md](./permissions.md), [performance.md](./performance.md), [../security.md](../security.md).

---

## 1. Provider Selection

| Provider | Best Fit | Trade-offs |
|---|---|---|
| **`react-native-maps`** (Apple Maps iOS / Google Maps Android) | Standard store locators, delivery pins, address pickers | Lowest bundle size; Apple Maps free on iOS; Google Maps SDK requires billing/key restriction |
| **`@rnmapbox/maps`** | Custom vector styles, heavy clustering, indoor/3D terrain, offline tile packs, fleet tracking | Superior rendering consistency cross-platform; MAU pricing + larger native binary |
| **Google Maps on iOS** | Turn-by-turn parity or Google Places/Street View visual consistency | Higher binary size + cross-platform API cost |

---

## 2. API Key Restriction (Mandatory Security Gate)

Mobile map SDK keys shipped in binaries are **publicly extractable**. Never ship an unrestricted Google Maps or Mapbox key:

- **Google Maps Android:** Restrict key by **Package Name** + **SHA-1/SHA-256 signing cert fingerprint** (Play App Signing + upload key + debug key separately) AND restrict **API surface** (only *Maps SDK for Android* — never enable Places/Geocoding/Directions unrestricted on the mobile key).
- **Google Maps iOS:** Restrict key by **iOS Bundle Identifier** + **Maps SDK for iOS**.
- **Mapbox:** Use a **public (`pk.*`) scoped token** strictly for tile downloads; **never** embed a secret (`sk.*`) token in the app.
- **Proxy billable REST calls (Geocoding, Directions, Distance Matrix)** through your backend with auth, rate limits, and Redis caching to prevent quota theft and cost spikes.

---

## 3. Rendering Performance (Zero Marker Lag)

- **Never mount > 100 raw custom React `<Marker>` views simultaneously.** Each custom marker snapshots a bitmap and blows up memory/FPS on Android.
- **Cluster markers aggressively** using `supercluster` (or native Mapbox GeoJSON `cluster: true` SymbolLayer). Render cluster bubbles natively via GPU layers wherever possible.
- **Disable continuous view tracking** on static Google Maps markers: `tracksViewChanges={false}` once custom marker image finishes loading (cuts Android GPU redraws massively).
- **Viewport-bounded API fetching:** Debounce `onRegionChangeComplete` by **250–400ms**, abort previous in-flight requests (`AbortSignal`), and query strictly within `{ north, south, east, west }` bounding box + server-side cap (`limit <= 200`). Never fetch 50,000 global coordinates to client RAM.
- **Throttle real-time driver/fleet markers** (e.g., 1–2s updates + Reanimated/native interpolation) instead of 60Hz WebSocket state dumps into React state.

---

## 4. Battery & Privacy Discipline for Location

- **Default to `While Using App` + reduced/balanced accuracy** (`Location.Accuracy.Balanced` ~100m) for store finders, weather, and search.
- Use `High` / `BestForNavigation` **strictly** during active turn-by-turn navigation or live delivery tracking, and stop watchers immediately on screen blur or trip completion.
- **Background location** requires explicit prominent disclosure modal, Android foreground service notification (Play Store mandatory declaration), and Apple App Store justification video.
- **Zero raw GPS logging** in analytics/Sentry breadcrumbs; coarse-grain (city/region or geohash prefix) if telemetry genuinely needs geography.

---

## 5. Graceful Failure States

- Wrap `<MapView>` in a scoped [ErrorBoundary](../error-handling.md) (WebGL/Metal/Play Services missing devices can throw natively).
- Handle Android devices without Google Play Services gracefully (offer list view fallback).
- Always provide an accessible **list-view toggle** alongside map views (mandatory WCAG accessibility parity — screen-reader users cannot pan map pins effectively).
- **Android TextureView vs SurfaceView:** Use `SurfaceView` (default) for best FPS; switch only if clipping inside animated sheets/modals causes black frames.
