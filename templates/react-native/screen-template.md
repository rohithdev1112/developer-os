# React Native Screen Specification: `<ScreenName>Screen`

> **Route:** `app/(tabs)/<route>.tsx` (Expo Router) or `src/screens/<ScreenName>Screen.tsx`  
> **Platform Support:** iOS 15+ & Android 8.0+ (API 26+)  
> **Offline Mode:** Read-cached | Read-only offline | Queueable mutations

---

## 1. Layout, Safe Areas & Keyboard Handling

- Wrap root in `<SafeAreaView edges={['top', 'bottom']}>` (or consume `useSafeAreaInsets()` for custom headers/footers).
- Wrap form screens in `<KeyboardAvoidingView behavior={Platform.OS === 'ios' ? 'padding' : undefined}>` + `<ScrollView keyboardShouldPersistTaps="handled">`.
- Minimum touch target: **`44x44 pt` (iOS) / `48x48 dp` (Android)** (`hitSlop` if icon is visually smaller).
- Support Dynamic Type / font scaling without truncating critical labels or amounts.

---

## 2. Explicit UI States (All 4 Required)

| State | Expected Behavior |
|---|---|
| **Loading** | Skeleton matching final list/card geometry (avoid full-screen blocking spinners for reads) |
| **Empty** | Clear message + primary action button |
| **Error** | Friendly inline error card with `Retry` button + offline detection notice |
| **Success** | Virtualized `FlashList` / `FlatList` with `keyExtractor`, pull-to-refresh (`RefreshControl`), and pagination footer |

---

## 3. Data, Storage & Security Rules

- Store access/refresh tokens **exclusively** in Keychain/Keystore via `secure-storage-template.ts` (`expo-secure-store`). Never `AsyncStorage`.
- Never log PII, auth headers, or push tokens in production builds.
- Validate deep-link parameters strictly with Zod before navigating or issuing API calls.
- Cancel in-flight requests on screen blur/unmount via `AbortController`.

---

## 4. Accessibility & Performance

- Set `accessibilityRole`, `accessibilityLabel`, and `accessibilityState` (`disabled`, `busy`, `selected`) on interactive elements.
- Provide `estimatedItemSize` (FlashList) or `getItemLayout` (fixed-height FlatList).
- Memoize list item components cleanly; avoid inline anonymous objects/functions in hot render paths.
- Respect `AccessibilityInfo.isReduceMotionEnabled()` for Reanimated transitions.

---

## 5. Verification Checklist

- [ ] Tested on small Android (`360dp`) and iOS notch/Dynamic Island devices.
- [ ] Tested offline transition, airplane-mode retry, and token expiration refresh.
- [ ] Keyboard does not cover primary CTA or active input.
- [ ] Maestro / Detox E2E flow covers primary user path.
