# React Native: State Management Architecture

> **Purpose:** Clear ownership boundaries between server state (TanStack Query), client/UI state (Zustand), URL/route state, form state, and encrypted/persistent device storage (MMKV / SQLite / SecureStore).  
> **Companions:** [api.md](./api.md), [auth.md](./auth.md), [forms.md](./forms.md), [advanced/offline.md](./advanced/offline.md).

---

## 1. State Ownership Matrix (Zero Duplicate Sources of Truth)

Mixing server data inside Redux/Zustand stores creates stale-cache bugs, race conditions, and manual loading boilerplate. Assign every piece of state to exactly **one** layer:

| State Category | Tool | Examples | Persistence |
|---|---|---|---|
| **Server / Async State** | **TanStack Query v5** | Orders, invoices, user profile, paginated feeds | Optional selective MMKV persister (non-sensitive only) |
| **Global Client / Ephemeral UI** | **Zustand** (with atomic selectors) | Active filters, audio player state, sidebar/sheet UI, auth status enum | Optional non-sensitive preferences via MMKV |
| **Route / Deep-Link State** | **Expo Router / Navigation params** | `orderId`, `tab`, `searchQuery`, `sort` | Handled by navigator |
| **Form State** | **React Hook Form** | Inputs, dirty/touched, field validation | Optional non-sensitive draft |
| **Offline-First Transactional Data** | **SQLite (`op-sqlite` / `expo-sqlite`) / WatermelonDB** | Field-service records, POS queues, offline CRM | Encrypted/local SQLite DB + sync outbox |
| **Secrets & Auth Tokens** | **SecureStore / Keychain** | Refresh token, encryption key, biometric key | Hardware-backed Keystore/Keychain |
| **Fast Sync KV Preferences** | **MMKV** (optionally encrypted) | Theme mode, onboarding flag, feature flags | Device disk (sync C++/JSI) |

---

## 2. TanStack Query Configuration for Mobile

```ts
// src/shared/api/queryClient.ts
import { AppState, type AppStateStatus } from 'react-native';
import NetInfo from '@react-native-community/netinfo';
import { QueryClient, focusManager, onlineManager } from '@tanstack/react-query';
import { ApiError } from './errors';

// Wire mobile lifecycle to TanStack Query
onlineManager.setEventListener((setOnline) =>
  NetInfo.addEventListener((state) => {
    setOnline(Boolean(state.isConnected && state.isInternetReachable !== false));
  }),
);

export function bindQueryFocusToAppState(): () => void {
  const sub = AppState.addEventListener('change', (status: AppStateStatus) => {
    focusManager.setFocused(status === 'active');
  });
  return () => sub.remove();
}

export const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 30_000,         // 30s fresh window cuts redundant cellular refetches
      gcTime: 5 * 60_000,        // 5 min memory retention
      refetchOnReconnect: true,
      retry(failureCount, error) {
        if (error instanceof ApiError && !error.isRetryable) return false;
        return failureCount < 2;
      },
      retryDelay: (attempt) => Math.min(10_000, 500 * 2 ** attempt) * (0.5 + Math.random() * 0.5),
    },
    mutations: {
      retry: false, // Never auto-retry mutations without explicit idempotency key orchestration
    },
  },
});
```

### Query Key Factory Discipline (Tenant-Scoped!)
Always include `tenantId` (or active workspace ID) in query keys so switching organizations never serves cached records from Tenant A to Tenant B:

```ts
// features/orders/api/orders.queries.ts
export const orderKeys = {
  all: (tenantId: string) => ['orders', tenantId] as const,
  lists: (tenantId: string) => [...orderKeys.all(tenantId), 'list'] as const,
  list: (tenantId: string, filters: OrderFilters) => [...orderKeys.lists(tenantId), filters] as const,
  detail: (tenantId: string, orderId: string) => [...orderKeys.all(tenantId), 'detail', orderId] as const,
};
```

### Optimistic Updates Rules
- Use optimistic updates **only** for low-risk, reversible actions (like, bookmark, status toggle, checklist item).
- Always snapshot previous cache in `onMutate`, roll back in `onError`, and `invalidateQueries` in `onSettled`.
- **Never** optimistically finalize financial payments, stock deductions, or legal approvals — wait for server confirmation with explicit pending state.

---

## 3. Zustand Store Standards (Prevent Re-Render Storms)

```ts
// src/features/catalog/model/filter.store.ts
import { create } from 'zustand';

interface CatalogFilterState {
  categoryId: string | null;
  sortBy: 'relevance' | 'price_asc' | 'price_desc';
  inStockOnly: boolean;
  setCategory: (id: string | null) => void;
  setSortBy: (sort: CatalogFilterState['sortBy']) => void;
  toggleInStock: () => void;
  reset: () => void;
}

const INITIAL_STATE = {
  categoryId: null,
  sortBy: 'relevance' as const,
  inStockOnly: false,
};

export const useCatalogFilterStore = create<CatalogFilterState>()((set) => ({
  ...INITIAL_STATE,
  setCategory: (categoryId) => set({ categoryId }),
  setSortBy: (sortBy) => set({ sortBy }),
  toggleInStock: () => set((s) => ({ inStockOnly: !s.inStockOnly })),
  reset: () => set(INITIAL_STATE),
}));
```

- **Always subscribe with granular selectors:** `const sortBy = useCatalogFilterStore((s) => s.sortBy);` — **never** `const { sortBy } = useCatalogFilterStore();` (subscribes component to the entire store).
- When selecting a derived object, wrap with `useShallow` from `zustand/react/shallow` to prevent render loops on new object identities.
- Reset user/tenant-scoped stores on logout via a central `resetAllClientStores()` registry.

---

## 4. MMKV Storage Hygiene

- Prefer `react-native-mmkv` (~30× faster than `AsyncStorage`, synchronous JSI reads, zero async flash) for non-sensitive preferences, query cache persistence, and flags.
- Partition MMKV by scope: `deviceStorage` (theme, locale, install sentinel) vs `userStorage` (cleared atomically on logout).
- For sensitive cached metadata (never raw refresh tokens — keep those in Keychain/SecureStore), initialize MMKV with an encryption key stored in SecureStore/Keychain.
