# Project Blueprint: React Native Expo Production App

> **Stack:** Expo SDK (New Architecture + Hermes), Expo Router (typed routes), TypeScript strict, TanStack Query  
> **Builds & Release:** EAS Build + EAS Submit + signed runtime-versioned OTA updates

---

## 1. Repository Layout

```text
<project-name>/
├── app/                          # Expo Router file-based navigation
│   ├── (auth)/                   # Sign-in, MFA, onboarding
│   ├── (tabs)/                   # Primary bottom-tab screens
│   ├── _layout.tsx               # Root providers (SafeArea, Query, Theme, ErrorBoundary)
│   └── +not-found.tsx
├── src/
│   ├── features/<domain>/        # Screens, hooks, Zod schemas, components
│   ├── lib/
│   │   ├── api-client.ts         # templates/react-native/api-client-template.ts
│   │   ├── secure-storage.ts     # templates/react-native/secure-storage-template.ts
│   │   ├── env.ts                # Zod-validated public runtime config
│   │   └── telemetry.ts          # Scrubbed crash/perf reporting
│   └── components/ui/            # Accessible primitives (>= 44pt/48dp hit targets)
├── .maestro/                     # End-to-end device smoke flows
├── app.json                      # templates/react-native/app-json-template.json
└── eas.json                      # dev / preview / production build profiles
```

---

## 2. Security & Mobile Hardening

- **Secrets:** Zero private API keys in `EXPO_PUBLIC_*` variables — anything bundled in JS is public.
- **Storage:** Tokens only in `expo-secure-store` (Keychain/Keystore). Non-sensitive UI cache in `AsyncStorage`/MMKV.
- **Transport:** Enforce HTTPS (`NSAllowsArbitraryLoads: false`, Android network security config).
- **Android Backups:** Set `allowBackup: false` to prevent sensitive state extraction via backups.
- **Deep Links:** Verified Universal Links / App Links with Zod parameter validation before navigation.

---

## 3. Offline & Performance Strategy

- Persist non-sensitive query cache for instant cold start; show explicit offline banner & retry affordance.
- Use `FlashList` / virtualized `FlatList` for all scrollable lists > 20 items.
- Use `expo-image` with disk caching and explicit aspect ratios.
- Honor `AccessibilityInfo.isReduceMotionEnabled()` for Reanimated animations.

---

## 4. Store Release Gate

- [ ] Privacy manifest (iOS `PrivacyInfo.xcprivacy`) and Play Data Safety declarations match actual SDKs.
- [ ] Minimum permissions requested; unused permissions blocked in `app.json`.
- [ ] Verified on physical low-end Android and current iOS device in release (minified/Hermes) mode.
- [ ] Crash-free smoke test via Maestro passes against staging API.
