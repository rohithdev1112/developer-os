# Caching & Data Fetching Standards

> **Scope:** Server Component fetching, Next.js caching/revalidation semantics, TanStack Query v5 architecture, cache key hygiene, tenant isolation, optimistic updates, and waterfall elimination.  
> **Companion:** [nextjs-standards.md](./nextjs-standards.md), [api-layer.md](./api-layer.md), [state-management.md](./state-management.md), [performance.md](./performance.md).

---

## 1. Choosing the Right Fetching Layer

| Scenario | Primary Mechanism |
|---|---|
| Initial page load, SEO content, authenticated SSR views | **Server Components** calling DAL directly (parallelized) |
| Interactive polling, infinite scroll, client filtering, optimistic mutations | **TanStack Query v5** (optionally hydrated from RSC via `HydrationBoundary`) |
| Same-app form mutations with minimal JS | **Server Actions** + `revalidateTag` |
| Static/semi-static public CMS/catalog pages | Cached RSC / ISR with tag-based on-demand revalidation |
| External APIs / webhooks / mobile clients | Versioned Route Handlers (`/api/v1/...`) with explicit HTTP `Cache-Control` |

**Never** call `fetch('/api/...')` from a Server Component to call your own backend routes—invoke the DAL directly to avoid loopback HTTP overhead and header/cookie forwarding bugs.

---

## 2. Next.js Server Caching & Revalidation Rules

1. **Be explicit about caching.** Next.js 15+ defaults `fetch` and Route Handlers to **uncached (`no-store`)**. Never assume implicit caching or implicit freshness—state intent explicitly via cache directives (`no-store`, `revalidate`, or `'use cache'` + `cacheTag` / `cacheLife` where enabled).
2. **Never cache user-specific or tenant-specific responses in a shared public cache without tenant + user scoping.**
   - Every cache key/tag for multi-tenant data **must** include `tenantId` (e.g., `` `tenant:${tenantId}:invoices` ``).
   - Never cache responses that read `cookies()`/`headers()` inside unkeyed global caches.
3. **Deduplicate per-request reads** with React `cache()` around session verification and shared entity lookups invoked by both `generateMetadata` and `page.tsx`.
4. **Invalidate after transaction commit**, never before. Prefer granular `revalidateTag(...)` over broad `revalidatePath('/', 'layout')` which destroys cache efficiency app-wide.
5. **Enforce CDN/HTTP headers explicitly** on Route Handlers:
   - Authenticated/PII responses: `Cache-Control: private, no-store`.
   - Immutable content-hashed assets: `Cache-Control: public, max-age=31536000, immutable`.
   - Public semi-static JSON: `Cache-Control: public, s-maxage=60, stale-while-revalidate=300`.

---

## 3. Eliminating Waterfalls

Sequential awaits turn fast queries into slow pages. Always initiate independent reads concurrently:

```tsx
// Good: parallel execution
const [summary, recentInvoices, teamCount] = await Promise.all([
  getBillingSummary(session.tenantId),
  listRecentInvoices(session.tenantId, { limit: 10 }),
  countActiveMembers(session.tenantId),
]);
```

- Wrap independently slow regions (e.g., analytics charts) in separate async Server Components inside `<Suspense>` boundaries so critical content paints immediately.
- Never fetch inside loops (N+1 UI requests)—batch via list/bulk endpoints or DAL joins.

---

## 4. TanStack Query v5 Standards

### 4.1 Global `QueryClient` Defaults
Instantiate `QueryClient` **per request on the server** (or via React `useState` / singleton strictly in the browser) so SSR never leaks cached data between users/tenants.

```ts
import { QueryClient } from '@tanstack/react-query';
import { ApiError } from '@/lib/http/api-error';

export function makeQueryClient(): QueryClient {
  return new QueryClient({
    defaultOptions: {
      queries: {
        staleTime: 30_000, // 30s default; tune per domain volatility
        gcTime: 5 * 60_000,
        refetchOnWindowFocus: false, // Enable explicitly on real-time views
        retry: (failureCount, error) => {
          if (error instanceof ApiError && error.status >= 400 && error.status < 500) {
            return error.status === 429 && failureCount < 2;
          }
          return failureCount < 2;
        },
      },
      mutations: {
        retry: false, // Never auto-retry non-idempotent writes without idempotency keys
      },
    },
  });
}
```

### 4.2 Hierarchical, Tenant-Scoped Query Key Factory
Never hardcode inline query key arrays across components. Centralize keys per feature and **always include `tenantId`** for multi-tenant apps:

```ts
import type { InvoiceListParams } from '../schemas/invoice.schema';

export const invoiceKeys = {
  all: (tenantId: string) => ['tenant', tenantId, 'invoices'] as const,
  lists: (tenantId: string) => [...invoiceKeys.all(tenantId), 'list'] as const,
  list: (tenantId: string, params: InvoiceListParams) =>
    [...invoiceKeys.lists(tenantId), params] as const,
  details: (tenantId: string) => [...invoiceKeys.all(tenantId), 'detail'] as const,
  detail: (tenantId: string, invoiceId: string) =>
    [...invoiceKeys.details(tenantId), invoiceId] as const,
};
```

### 4.3 `queryOptions` Helper & Cancellation
- Define reusable `queryOptions(...)` factories so RSC prefetching, `useQuery`, and `useSuspenseQuery` share identical keys, types, and `queryFn`.
- Always forward `signal` from `queryFn: ({ signal }) => fetchInvoices(params, { signal })` so aborted navigations cancel in-flight network requests.
- Use `placeholderData: keepPreviousData` (v5) on paginated/filtered tables to prevent jarring loading flickers during page transitions.

### 4.4 Mutations & Optimistic Updates
- **Financial / destructive / irreversible actions (payments, refunds, ledger posts, deletes):** do **NOT** use optimistic updates. Wait for authoritative server confirmation and show pending UI state.
- **Reversible low-risk actions (bookmark toggle, kanban reorder, notification read):** optimistic update pattern is mandatory to cancel queries, snapshot previous cache, rollback in `onError`, and invalidate in `onSettled`.
- **Sign-out & tenant switch:** call `queryClient.clear()` unconditionally to purge all cached tenant/user records from memory.

---

## 5. Cache Poisoning & Staleness Safeguards

- Do **not** persist TanStack Query caches to `localStorage` for authenticated, financial, or regulated applications.
- Keep `staleTime` conservative (`0–30s`) for mutable transactional records (inventory, balances, invoice status) and longer (`5–60min`) for static reference catalogs (countries, currencies, tax codes).
- Normalize cache invalidation at the mutation hook—UI components should not manually scatter `invalidateQueries` calls everywhere.
- Never silently swallow network errors inside `queryFn` by returning `[]`; throw typed errors so Query tracks error state, retries appropriately, and renders explicit recovery UI.

---

## 6. Anti-Patterns (Review Rejections)

- Calling `useQuery` without forwarding `signal` or without tenant scoping in the query key.
- Sharing a global module-level `QueryClient` instance across SSR requests (cross-user data leak).
- Failing to call `queryClient.clear()` on logout / tenant change.
- Auto-retrying `POST` payment/order mutations on timeout without an idempotency key.
- Using `useEffect` to manually trigger `refetch()` when props/params already belong in the query key.
- Using optimistic UI on money transfers, invoice issuance, or RBAC permission revocation.
