# React Query Standard (TanStack Query v5)

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [Standards Index](../../.ai/standards/README.md).  
> **Canonical Module 3 References:** [caching-data-fetching.md](../../.ai/frontend/caching-data-fetching.md), [api-layer.md](../../.ai/frontend/api-layer.md), [state-management.md](../../.ai/frontend/state-management.md), [error-handling.md](../../.ai/frontend/error-handling.md), [security/multi-tenant-isolation.md](../../.ai/security/multi-tenant-isolation.md), [performance.md](../../.ai/frontend/performance.md).  
> **Scope:** Operational execution blueprint for TanStack Query v5 server-state architecture, `QueryClient` lifecycle, tenant-scoped query keys, `queryOptions` factories, mutations, optimistic updates, cancellation, and cache hygiene.

---

## 1. Folder Structure

```text
src/
├── lib/
│   ├── query/
│   │   ├── query-client.ts       # makeQueryClient() factory (per-request SSR / singleton browser)
│   │   └── query-provider.tsx    # 'use client' QueryClientProvider + dev-only devtools
│   └── http/
│       ├── api-client.ts         # Typed fetch wrapper forwarding AbortSignal & auth cookies
│       └── api-error.ts          # Normalized ApiError (RFC 9457 ProblemDetails parser)
└── features/<domain>/
    ├── api/
    │   ├── <entity>.keys.ts      # Hierarchical tenant-scoped query key factory
    │   ├── <entity>.api.ts       # Pure HTTP transport functions (Zod-parsed responses)
    │   ├── <entity>.queries.ts   # Reusable queryOptions / infiniteQueryOptions + read hooks
    │   └── <entity>.mutations.ts # Mutation hooks owning cache invalidation & rollback
    ├── schemas/                  # Shared Zod DTO & list-param schemas
    └── __tests__/                # MSW-backed query & mutation integration tests
```

- Query keys, fetchers, `queryOptions` factories, and mutation hooks `MUST` live inside `src/features/<domain>/api/`. Inline query key arrays or raw `fetch()` calls inside UI components `MUST NOT` occur.
- `lib/query/query-client.ts` `MUST` export a factory function rather than a shared module-level singleton to prevent SSR cross-user cache leaks.

## 2. Naming Convention

| Artifact | Convention | Example |
|---|---|---|
| Query key factory | `<entity>Keys` | `invoiceKeys` |
| Key factory tiers | `all`, `lists`, `list`, `details`, `detail` | `invoiceKeys.list(tenantId, params)` |
| Pure fetcher | `<verb><Entity>` | `listInvoices`, `getInvoiceById` |
| `queryOptions` factory | `<entity><View>QueryOptions` | `invoiceDetailQueryOptions` |
| Read hook | `use<Entity>` / `use<Entities>` | `useInvoice`, `useInvoices` |
| Infinite query hook | `useInfinite<Entities>` | `useInfiniteAuditLogs` |
| Mutation hook | `use<Verb><Entity>` | `useCreateInvoice`, `useArchiveInvoice` |
| API module files | `<entity>.keys.ts`, `<entity>.api.ts`, `<entity>.queries.ts`, `<entity>.mutations.ts` | `invoice.queries.ts` |

- Query key segments `MUST` be immutable tuples (`as const`) beginning with tenant scope (`['tenant', tenantId, '<resource>', ...]`) in multi-tenant applications.
- Public static (non-tenant) catalog keys `MUST` use an explicit `'public'` namespace prefix (`['public', 'countries']`) to distinguish intentionally global data.

## 3. Architecture

- **Server-state boundary:** TanStack Query `MUST` be the single client cache for asynchronous server state. Server data `MUST NOT` be mirrored into Zustand, Redux, or React Context per [state-management.md](../../.ai/frontend/state-management.md).
- **Per-request `QueryClient` isolation:** On SSR / Next.js App Router, instantiate a fresh `QueryClient` per request (and via React `useState` lazy initialization or browser-only singleton in Client Components).
- **Global retry policy:** Queries `MUST NOT` blindly retry client `4xx` errors (`400`, `401`, `403`, `404`, `422`); retry only transient server/network failures and `429` (bounded to max 2 attempts with backoff). Mutations `MUST` default to `retry: false` — non-idempotent writes `MUST NOT` auto-retry without server-enforced idempotency keys.
- **Reusable `queryOptions`:** Define `queryOptions()` factories so RSC prefetching (`HydrationBoundary`), `useQuery`, and `useSuspenseQuery` share identical keys, return types, and `queryFn` definitions.
- **Strict request cancellation:** Every `queryFn` `MUST` accept and forward `signal` to the underlying HTTP client so route transitions and rapid filter changes cancel stale requests.
- **Explicit error propagation:** `queryFn` `MUST` throw typed `ApiError` instances on failure (never swallow errors by returning `[]` or `null`) so error states, retries, and recovery UI work deterministically.
- **Invalidation ownership:** Cache invalidation (`queryClient.invalidateQueries`) `MUST` be centralized inside mutation hooks (`onSuccess` / `onSettled`), never scattered across calling UI components.
- **Optimistic update policy:** Optimistic updates `MUST` follow the full cancel → snapshot → patch → rollback (`onError`) → invalidate (`onSettled`) contract and are permitted **only** for reversible, low-risk actions (bookmarks, read toggles, drag reordering).
- **URL-driven query parameters:** List filters, sort direction, search terms, and pagination cursors `SHOULD` originate from Zod-validated URL `searchParams` passed into the query key — never trigger manual `refetch()` via `useEffect`.

## 4. Security Rules

- **Mandatory tenant scoping:** Every multi-tenant query key `MUST` include `tenantId` (and `userId` for user-private resources) to eliminate cross-tenant cache bleed.
- **Logout & tenant-switch purge:** Sign-out and active-tenant switch flows `MUST` unconditionally execute `queryClient.clear()` (and cancel in-flight queries) so Tenant A records never flash or persist for Tenant B per [auth-client.md](../../.ai/frontend/auth-client.md).
- **Zero persistent cache for sensitive data:** Persisting the Query cache to `localStorage`/`sessionStorage`/`IndexedDB` `MUST NOT` be enabled for authenticated, PII, financial, or regulated applications.
- **No optimistic financial or security mutations:** Payments, refunds, ledger postings, invoice issuances, permission grants/revocations, and destructive deletes `MUST NOT` use optimistic updates — wait for authoritative server confirmation.
- **Response schema validation:** Every `queryFn` `MUST` validate incoming JSON payloads via Zod at the API boundary so malformed or spoofed fields cannot corrupt the cache or UI.
- **Zero credential leakage in keys:** Tokens, API keys, passwords, raw emails, SSNs, or sensitive PII `MUST NOT` be placed inside query keys (keys are serialized, inspected in DevTools, and sometimes logged).
- **DevTools isolation:** `@tanstack/react-query-devtools` `MUST` be excluded or gated strictly behind non-production environments.

## 5. Performance Rules

- **Intentional `staleTime` & `gcTime`:** Configure conservative `staleTime` (`0–30s`) for mutable transactional records (balances, inventory, invoice status) and longer (`5–60min`) for static reference catalogs (countries, currencies, tax codes). Set `refetchOnWindowFocus: false` globally and opt in explicitly only for live operational dashboards.
- **Smooth pagination:** Paginated and filtered tables `MUST` use `placeholderData: keepPreviousData` (v5) to avoid jarring loading-skeleton flashes between transitions.
- **Selective subscriptions:** Components reading a single derived field from large cached payloads `SHOULD` use `select` (pure, stable function) or narrow query endpoints to avoid unnecessary re-renders.
- **Eliminate request waterfalls:** Parallel independent queries `MUST` execute via `useQueries` or sibling components / RSC prefetching — never gate query B on unrelated query A.
- **Structural sharing & bounded caches:** Keep list endpoints cursor-paginated; avoid caching unbounded multi-megabyte collections in memory. For infinite lists, monitor page count and tune `maxPages` where unbounded scrolling is expected.
- **Exact invalidation scope:** Prefer targeted key prefixes (`invoiceKeys.lists(tenantId)` or `invoiceKeys.detail(tenantId, id)`) over broad `queryClient.invalidateQueries()` wipes.

## 6. Testing Rules

Follow [frontend/testing.md](../../.ai/frontend/testing.md) and [standards/testing-standards.md](../../.ai/standards/testing-standards.md):

| Scenario | Tooling | Mandatory Assertion |
|---|---|---|
| Query lifecycle (4 states) | Vitest + RTL + MSW | Loading, empty, error (+ retry recovery), and success render accurately |
| Retry & cancellation | Vitest + MSW | No retry on `400/401/403/404`; bounded retry on `500/429`; `AbortSignal` forwarded |
| Optimistic rollback | Vitest + RTL + MSW | UI updates immediately, rolls back to exact snapshot on `500`, surfaces error alert |
| Tenant & logout isolation | Vitest / Playwright | `tenantId` scopes cache; `queryClient.clear()` wipes cached records on sign-out/switch |
| Mutation safety | Vitest + MSW | Non-idempotent POST does not auto-retry on network failure; invalidation fires post-commit |

- Tests `MUST` create a fresh `QueryClient` with `retry: false` per test case (never share test cache state across specs).
- Mock at the HTTP layer with **MSW**, not by mocking `useQuery` or `QueryClient` internals.

## 7. Code Review Checklist

- [ ] No module-level singleton `QueryClient` shared across SSR requests.
- [ ] All query keys come from a centralized feature `<entity>Keys` factory and include `tenantId` (where multi-tenant).
- [ ] Zero PII, secrets, or tokens inside query key arrays.
- [ ] Every `queryFn` forwards `AbortSignal` and validates JSON responses via Zod.
- [ ] Errors throw typed `ApiError` instances (zero swallowed catches returning empty arrays).
- [ ] Mutations default to `retry: false` and own targeted cache invalidation.
- [ ] Financial, destructive, and RBAC mutations do NOT use optimistic updates.
- [ ] Reversible optimistic mutations cancel, snapshot, rollback on error, and invalidate on settle.
- [ ] `queryClient.clear()` wired to sign-out and tenant-switch flows.
- [ ] No server data copied into Zustand/Context or persisted to `localStorage`.

## 8. Common Mistakes

| Mistake | Impact | Required Fix |
|---|---|---|
| Global singleton `QueryClient` in Next.js SSR | Cross-user/cross-tenant data leak | Instantiate fresh `QueryClient` per request |
| Hardcoded inline query key strings across files | Missed invalidations, subtle cache divergence | Centralize `<entity>Keys` factory |
| Missing `tenantId` in query key | Tenant A cache displayed after switching to Tenant B | Prefix multi-tenant keys with `['tenant', tenantId, ...]` |
| Auto-retrying failed `POST` payments/orders | Duplicate charges or duplicate records | Enforce `retry: false` on mutations + idempotency keys |
| Optimistic UI on invoice issue / RBAC revoke | Misleading UI pretending critical state succeeded | Wait for server confirmation before mutating cache |
| Swallowing `fetch` errors inside `queryFn` | Query thinks request succeeded with `[]` | Throw typed `ApiError` so error UI renders |
| Forgetting to forward `signal` | Race conditions & wasted bandwidth on rapid filtering | Pass `{ signal }` from `queryFn` to HTTP client |
| Calling `refetch()` inside `useEffect` on prop change | Duplicate requests, broken cache semantics | Include reactive params directly in the query key |

## 9. AI Instructions

1. **Inspect existing API layer first:** Read [caching-data-fetching.md](../../.ai/frontend/caching-data-fetching.md), `src/lib/query/`, and sibling feature `api/` modules before creating hooks.
2. **Use TanStack Query v5 APIs exclusively:** `MUST NOT` emit deprecated v4 signatures (`cacheTime`, `keepPreviousData: true` boolean, `onSuccess`/`onError` callbacks on `useQuery`). Use `gcTime`, `placeholderData: keepPreviousData`, and `queryOptions`.
3. **Mandate tenant scoping & cancellation:** Always include `tenantId` in multi-tenant keys and forward `signal` in every `queryFn`.
4. **Separate mutation safety:** Never generate optimistic updates for money, destructive deletes, or authorization changes; always set `retry: false` on mutations.
5. **Centralize keys & invalidation:** Place keys, fetchers, query options, and mutations in their respective feature `api/` modules.
6. **Test with MSW:** Write integration tests covering error/403/empty states and rollback behavior using fresh per-test `QueryClient` instances.

## 10. Production Checklist

- [ ] `makeQueryClient()` verified isolated per SSR request with zero global server state leakage.
- [ ] `queryClient.clear()` + cancellation verified on sign-out, session expiry, and tenant switch.
- [ ] Global retry policy skips `4xx` (except bounded `429`) and disables mutation retries.
- [ ] Every `queryFn` parses responses via Zod and throws normalized `ApiError` on non-2xx responses.
- [ ] Zero persistent browser storage (`persistQueryClient`) configured for authenticated/regulated apps.
- [ ] `staleTime` values intentionally tuned per domain volatility (transactional vs catalog).
- [ ] Cursor pagination and `keepPreviousData` verified on large list tables with zero layout thrash.
- [ ] React Query DevTools verified absent or strictly gated from production bundle.
- [ ] MSW integration tests cover loading, empty, error, optimistic rollback, and tenant-isolation paths.
