# React Native Advanced: Testing Strategy (Unit, Integration, Detox & Maestro)

> **Purpose:** Risk-based mobile testing pyramid covering Jest + React Native Testing Library (unit/component), MSW API contract mocking, native module testing, Maestro & Detox E2E automation, visual regression, and CI flake elimination.  
> **Companions:** [release.md](./release.md), [performance.md](./performance.md), [../error-handling.md](../error-handling.md).

---

## 1. Mobile Testing Pyramid

| Layer | Tooling | Speed | Target Scope |
|---|---|---|---|
| **Unit Tests** | Jest / Vitest | `< 5s` | Pure domain logic (`model/`), Zod schemas, currency/minor-unit math, reducers, offline conflict mergers |
| **Component & Hook Tests** | React Native Testing Library (`@testing-library/react-native`) + MSW | `10–30s` | Form validation, loading/empty/error/success states, accessibility roles, TanStack Query hooks |
| **Native Module Tests** | XCTest (Swift) / JUnit (Kotlin) | `30–60s` | Custom Expo Modules / TurboModules parsing, edge errors, permissions wrappers |
| **E2E Critical-Path Tests** | **Maestro** (default) or **Detox** (deep RN gray-box) | `2–8m` | Compiled release/profile build: auth, core revenue flow, deep links, offline banner, logout |
| **Manual Exploratory** | Physical iOS + low-end Android | Release gate | Gestures, biometrics, camera, push tap, Dark Mode, Dynamic Type 1.8×, VoiceOver/TalkBack |

---

## 2. Maestro vs Detox Decision Guide

| Criterion | Maestro | Detox |
|---|---|---|
| Setup & maintenance | **Minimal** — declarative YAML, zero native build instrumentation | Higher — native EarlGrey/Espresso instrumentation |
| Cross-app system flows (OS permission prompts, WebView, Push, Safari) | **Native support** | Limited / clunky |
| Execution reliability & auto-wait | Strong built-in flakiness retries & hierarchy waiting | Deterministic JS/native idle synchronization |
| Jest/TS programmable assertions | JS helper scripts supported, mostly YAML | Full TypeScript inside Jest runner |
| Best default for modern Expo/RN CI | **Default Yes** (plus EAS Workflows / Maestro Cloud) | When deep custom RN idle sync or existing investment demands it |

---

## 3. Component Test Discipline (RNTL)

- **Query by accessibility semantics, never internal component names or test-only hacks:** `getByRole('button', { name: /sign in/i })`, `getByLabelText('Email')`. Use `testID` strictly as last resort when text is dynamic/non-unique (e.g., list row delete buttons).
- **Test user-visible behavior, never implementation state** (don't assert `useState` values or spy on private helper methods).
- **Mock at the network boundary (MSW)** instead of mocking `useQuery` or `apiRequest` directly — this verifies real error mapping, loading skeletons, retry behavior, and Zod schema parsing together.
- Always assert **all 4 UI states**: loading, empty, error (with working retry button), and success.

---

## 4. Production Maestro Smoke Flow Example

```yaml
# .maestro/smoke/01-signin-and-order.yaml
appId: com.company.app.staging
tags:
  - smoke
  - critical-path
env:
  TEST_EMAIL: ${MAESTRO_TEST_EMAIL}
  TEST_PASSWORD: ${MAESTRO_TEST_PASSWORD}
---
- launchApp:
    clearState: true
- assertVisible: "Sign in"
- tapOn:
    id: "email-input"
- inputText: ${TEST_EMAIL}
- tapOn:
    id: "password-input"
- inputText: ${TEST_PASSWORD}
- hideKeyboard
- tapOn:
    text: "Sign in"
- extendedWaitUntil:
    visible: "Orders"
    timeout: 15000
- assertVisible: "Recent Orders"
- tapOn:
    id: "profile-tab"
- tapOn: "Sign out"
- assertVisible: "Sign in"
```

---

## 5. Flake Elimination & CI Rules

- **Never put arbitrary `sleep(3000)` waits** in tests — wait explicitly on visible UI elements (`extendedWaitUntil` / `waitFor`).
- **Isolate test data:** Seed dedicated ephemeral staging test accounts via API before E2E runs; never share mutable records between parallel CI jobs.
- **Disable system animations** on Android emulators during E2E runs (`window_animation_scale 0`, `transition_animation_scale 0`).
- **Capture failure artifacts automatically:** Screenshot + view hierarchy XML + video + device logs (`adb logcat` / simulator logs) on every CI failure.
- **Quarantine flaky tests strictly:** Fix or quarantine within 48 hours; never normalize blind `retry: 3` hiding real race conditions or crash bugs.
- **Never commit real credentials** in YAML flows — inject via CI secrets (`MAESTRO_TEST_EMAIL`, `MAESTRO_TEST_PASSWORD`).
