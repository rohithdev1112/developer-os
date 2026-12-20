# React Native Testing (RNTL, Maestro & Detox)

> **Purpose:** Reliable test strategy for Expo and Bare CLI mobile apps covering hooks/state, screen UX, accessibility, offline/retry behavior, and real simulator/emulator critical flows.  
> **Companion:** [../agents/mobile.md](../agents/mobile.md) | [../reviews/react-native-review.md](../reviews/react-native-review.md).

---

## 1. Portfolio Breakdown

| Layer | Tool | Target | Mocking Boundary |
|---|---|---|---|
| **Static** | `tsc --noEmit`, `eslint`, `expo-doctor` | Types, rules, SDK compatibility | N/A |
| **Unit** | Jest (`jest-expo`) | Formatters, reducers, Zod schemas, token refresh state machine, offline queue | Pure JS, frozen clock |
| **Component / Screen** | React Native Testing Library (`@testing-library/react-native`) | Loading/empty/error/offline/success states, form errors, `accessibilityRole`/`Label` | MSW for HTTP; typed mocks for SecureStore/Biometrics/Permissions |
| **E2E Device Flows** | **Maestro** (preferred for Expo/fast YAML) or **Detox** (gray-box RN) | Auth login, deep link handling, core transaction, offline banner/recovery, iOS/Android smoke | Dedicated local/staging API backend |

---

## 2. RNTL Component & Accessibility Rules

- Query with `getByRole`, `getByLabelText`, `getByPlaceholderText`, `getByText` — avoid `getByTestId` unless non-semantic.
- Use `userEvent` (`@testing-library/react-native`) for realistic press/type interactions instead of synthetic `fireEvent`.
- **Test all critical mobile states explicitly:**
  - Loading skeleton / submitting disabled state (double-tap prevention).
  - Empty list state & `FlashList` populated state.
  - Network failure / timeout / offline state with Retry action restoring view.
  - Permission denied state (camera/notifications/location) showing settings recovery prompt.
  - Single-flight `401` token refresh: two concurrent `401` requests trigger **exactly one** refresh call and replay both requests cleanly; failed refresh clears SecureStore and routes to sign-in.

```ts
// Example: deep-link schema guard unit test
it('rejects untrusted external redirect deep links', () => {
  expect(parseDeepLink('myapp://evil.example/reset?token=abc')).toEqual({ ok: false });
  expect(parseDeepLink('myapp://invoices/01JABC123')).toEqual({
    ok: true,
    route: { name: 'InvoiceDetail', params: { id: '01JABC123' } },
  });
});
```

---

## 3. Native Module Mocking Standards

- Keep minimal deterministic mocks in `jest.setup.ts` for native-only APIs (`expo-secure-store`, `react-native-reanimated`, `react-native-gesture-handler`, `NetInfo`).
- Back the `SecureStore` mock with an in-memory `Map` cleared in `afterEach` so auth flows actually assert write → read → delete lifecycle (never stub `getItemAsync` to return a hardcoded token forever).
- Assert zero sensitive tokens are ever passed to `AsyncStorage.setItem`.

---

## 4. Maestro / Detox E2E Critical Flows

1. Fresh install onboarding → login → biometric/session restore across app kill/relaunch.
2. Core revenue/business flow (e.g., create/approve record) verified against real test backend.
3. Offline mode toggle → user action queues/shows offline state without crash → reconnect recovers cleanly.
4. Valid & invalid deep-link invocation tests on both iOS simulator and Android emulator.
5. Android hardware back button closes modals/steps cleanly without exiting unexpectedly.

- Use deterministic element `testID` / `accessibilityLabel` identifiers; avoid coordinate taps or hardcoded `sleep` steps.
- Run JS bundle export check (`npx expo export --platform all` or Metro release bundle) on every PR touching dependencies or native config to catch Hermes/import errors before store builds.
