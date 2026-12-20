# React Native: Navigation Architecture (Expo Router & React Navigation)

> **Purpose:** Type-safe routing, declarative auth/role guards, modal/sheet patterns, deep-link safety, back-stack invariants, and screen-tracking telemetry for Expo Router v4+ and React Navigation v7+.  
> **Companions:** [auth.md](./auth.md), [advanced/deep-links.md](./advanced/deep-links.md), [folder-structure.md](./folder-structure.md), [error-handling.md](./error-handling.md).

---

## 1. Selection & Architecture Standard

- **Expo SDK 52+ projects:** Default to **Expo Router** (typed routes enabled via `experiments.typedRoutes: true`) for unified native stack + web URL parity + Universal/App Links.
- **Bare CLI / complex multi-stack native apps:** Use **React Navigation v7** with static or strictly typed `RootStackParamList` + native stack (`@react-navigation/native-stack`, backed by `react-native-screens`).
- **Avoid JS stack (`@react-navigation/stack`)** unless a custom JS-driven card transition cannot be achieved natively; native stack delivers smoother 60/120fps gestures and lower memory overhead.

---

## 2. Declarative Auth & Role Gating (No Imperative Redirect Races)

Never allow authenticated screens to mount briefly and call `navigation.navigate('Login')` inside `useEffect`. That leaks private views for 1–2 frames and leaves authenticated routes in the back stack.

### Expo Router (`src/app/_layout.tsx` + `<Stack.Protected>` / Group Layout)
```tsx
// src/app/_layout.tsx
import { useEffect } from 'react';
import { Stack } from 'expo-router';
import * as SplashScreen from 'expo-splash-screen';
import { useAuthStore } from '@/features/auth';
import { Providers } from '@/shared/providers/Providers';

SplashScreen.preventAutoHideAsync();

function RootNavigator() {
  const status = useAuthStore((s) => s.status); // 'hydrating' | 'authenticated' | 'unauthenticated'

  useEffect(() => {
    if (status !== 'hydrating') {
      void SplashScreen.hideAsync();
    }
  }, [status]);

  if (status === 'hydrating') return null;

  return (
    <Stack screenOptions={{ headerShown: false }}>
      <Stack.Protected guard={status === 'authenticated'}>
        <Stack.Screen name="(app)" />
      </Stack.Protected>
      <Stack.Protected guard={status === 'unauthenticated'}>
        <Stack.Screen name="(auth)" />
      </Stack.Protected>
      <Stack.Screen name="+not-found" />
    </Stack>
  );
}

export default function RootLayout() {
  return (
    <Providers>
      <RootNavigator />
    </Providers>
  );
}
```
> Keep the native splash screen visible until session hydration + initial theme + font readiness complete. For Expo Router versions prior to `Stack.Protected`, enforce `<Redirect href="/sign-in" />` inside `src/app/(app)/_layout.tsx` **before** rendering `<Stack />` / `<Tabs />`.

### Role-Based Route Guards
- Client guards control **UX only**. Backend APIs remain the authoritative RBAC/ABAC boundary.
- When an unprivileged user opens a deep link to an admin route, show a clean `403 Forbidden` screen with a "Go home" CTA rather than silently trapping them in a redirect loop.

---

## 3. Route Parameters & Deep-Link Hardening

Treat all navigation parameters (especially from Universal Links / push notifications / QR codes) as **untrusted external input**:

```ts
// src/app/(app)/orders/[orderId].tsx
import { useLocalSearchParams } from 'expo-router';
import { z } from 'zod';
import { OrderDetailScreen } from '@/features/orders';
import { InvalidRouteScreen } from '@/shared/ui/InvalidRouteScreen';

const OrderRouteParamsSchema = z.object({
  orderId: z.string().uuid(),
});

export default function OrderRoute() {
  const rawParams = useLocalSearchParams();
  const parsed = OrderRouteParamsSchema.safeParse(rawParams);

  if (!parsed.success) {
    return <InvalidRouteScreen message="This order link is invalid or expired." />;
  }

  return <OrderDetailScreen orderId={parsed.data.orderId} />;
}
```

- **Pass IDs, never full serialized domain objects**, through navigation params. Objects bloat serialized state, go stale immediately, and break deep links / state restoration.
- **Avoid open redirects:** When honoring a `?returnTo=` query param after login, allowlist internal route prefixes (`/orders/`, `/settings/`) and reject external schemes (`http://`, `javascript://`, `//evil.com`).

---

## 4. Navigator Topology & Modal Strategy

```text
RootStack
├── (auth) Stack         — SignIn, SignUp, MfaVerify, ForgotPassword
├── (app) Stack
│   ├── (tabs) Tabs      — 3–5 primary destinations (Home, Orders, Search, Profile)
│   ├── modals/          — Full-screen & formSheet presentations (NewOrder, Scanner)
│   └── detail routes    — Pushed natively ABOVE tabs so tab bar hides cleanly
```

- Use `presentation: 'formSheet'` (iOS native detents via `sheetAllowedDetents`) or `@gorhom/bottom-sheet` for lightweight contextual pickers; avoid stacking 3+ nested modals.
- Preserve tab stacks independently (each tab maintains its own stack history).
- Configure `screenOptions={{ freezeOnBlur: true }}` (from `react-native-screens`) on heavy screens to eliminate background re-renders while another tab/route is active.

---

## 5. Android Hardware Back Button & Analytics

- Intercept back button (`usePreventRemove` in RN v7 / Expo Router) **only** for unsaved destructive drafts or active multi-step checkout; never trap the user on top-level screens.
- Emit screen-view analytics **once** from a centralized root listener (`usePathname()` + `useGlobalSearchParams()` in Expo Router, or `onStateChange` in React Navigation) — **never** scatter manual `trackScreen()` calls inside every screen component.
- **Strip sensitive params** (tokens, emails, UUIDs if policy-sensitive) from analytics route names: log `/orders/[orderId]` template pattern, not raw PII query strings.

---

## 6. Performance Checklist

- [ ] No heavy synchronous computations inside route mount; render skeleton immediately and fetch via TanStack Query.
- [ ] Pass `unstable_settings = { initialRouteName: '(tabs)' }` (Expo Router) so deep links opened cold always render a functional Back button to Home instead of exiting the app.
- [ ] Lazy-load heavy non-initial routes/tabs (`lazy: true` on Tabs, dynamic imports on rarely used native widgets).
- [ ] Verify 100% swipe-back gesture continuity on iOS (`gestureEnabled: true`, except active payment/signing locks).
