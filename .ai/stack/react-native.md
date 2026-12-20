# Stack Blueprint: React Native (Expo & Bare CLI)

> **Purpose:** End-to-end production mobile architecture for iOS and Android business, SaaS, CRM/field, and consumer apps.  
> **Quick loader:** [../contexts/react-native.md](../contexts/react-native.md) | **Rules:** [../rules/react-native.md](../rules/react-native.md).

---

## 1. Reference Architecture (Feature-Sliced)

```text
src/
├── app/                          # Expo Router file-based routes (auth gate, tabs, modals)
├── features/<domain>/
│   ├── api/                      # Typed API hooks (TanStack Query), DTO mappers
│   ├── components/               # Domain UI components (memoized FlashList rows)
│   ├── screens/                  # Screen containers (loading/empty/error/offline/success)
│   └── schemas/                  # Zod validation schemas
├── components/ui/                # Design-token primitives (Button, Input, Sheet, Text)
├── lib/
│   ├── api-client.ts             # Timeout, token refresh mutex, RFC 9457 error parser
│   ├── secure-storage.ts         # Keychain/Keystore wrapper (expo-secure-store)
│   ├── offline-queue.ts          # Idempotent mutation outbox persisted safely
│   └── telemetry.ts              # Sanitized Sentry / analytics (zero PII)
└── theme/                        # Light/dark semantic tokens, spacing, typography
```

---

## 2. Core Technical Standards

| Concern | Default Choice | Hard Constraint |
|---|---|---|
| Framework | **Expo SDK 52+** (CNG / prebuild) + New Architecture | Bare CLI only when custom native SDK mandates it |
| Navigation | **Expo Router** (or React Navigation v7) | Typed params; validate every deep link before acting |
| Engine | **Hermes** enabled on iOS & Android | Avoid heavy runtime polyfills / `Intl` gaps |
| Token Storage | `expo-secure-store` / `react-native-keychain` | **Never** `AsyncStorage` for JWTs/refresh tokens |
| Lists & Media | `FlashList` + `expo-image` | Explicit image dimensions; memoized `renderItem` |
| State & Forms | TanStack Query v5 + Zustand + React Hook Form + Zod | Refresh-token single-flight mutex on concurrent `401`s |
| Motion & Gestures | `react-native-reanimated` + `react-native-gesture-handler` | UI-thread worklets; respect `useReducedMotion()` |
| Testing | Jest + RNTL (unit/comp) + **Maestro** (E2E) | Test real release-mode builds on iOS & Android |

---

## 3. Token Refresh Single-Flight Rule

When 4 parallel API calls receive `401 Unauthorized` simultaneously, **only one** refresh request may execute. Queue the remaining 3 calls behind the in-flight refresh promise; if refresh fails, wipe Keychain/Keystore tokens, clear TanStack Query cache (no cross-user data leak!), and redirect cleanly to sign-in.

---

## 4. Release & Store Readiness Checklist
- [ ] Environment profiles separated (`development`, `preview`, `production`) via EAS Build / native flavors.
- [ ] Cleartext traffic disabled, ProGuard/R8 verified, Hermes enabled, debug logs stripped.
- [ ] Privacy manifests (iOS `PrivacyInfo.xcprivacy`) and Android Data Safety declarations match actual SDK usage.
- [ ] Crash reporting source maps uploaded; OTA update (`expo-updates`) rollout staged with rollback tested.
