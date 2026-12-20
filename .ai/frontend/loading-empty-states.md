# Loading, Empty, Error & Partial States

> **Scope:** Complete four-state (plus partial/stale) UI discipline ensuring predictable layout stability (zero CLS), accessible status announcements, and actionable user recovery.  
> **Companion:** [error-handling.md](./error-handling.md), [performance.md](./performance.md), [accessibility.md](./accessibility.md), [animations.md](./animations.md).

---

## 1. Mandatory UI State Completeness

Every data-driven view, table, card, chart, or drawer **must explicitly design and implement all four core states** (plus optimistic/stale refinement where relevant):

| State | Visual Representation | Accessibility Requirement |
|---|---|---|
| **Loading (initial)** | Geometry-matched skeleton (`animate-pulse`) or subtle inline spinner for buttons | `aria-busy="true"`, concise `sr-only` loading label |
| **Refetching / Stale** | Keep existing content visible; show slim top progress indicator or subtle badge | Do **not** wipe tables back to full skeletons on filter/page change |
| **Empty (zero records)** | Clear icon/illustration + concise heading + 1-line explanation + primary CTA | Distinct copy for *no data yet* vs *no search/filter matches* |
| **Error** | Inline banner or section fallback + specific safe message + Retry button | `role="alert"`, preserve user filters/form inputs |
| **Success** | Real rendered content; transient confirmation toast for mutations | `role="status"` / `aria-live="polite"` for non-urgent toasts |

---

## 2. Skeleton & Layout-Stability Rules (CLS = 0)

- **Match exact dimensions** of final rendered content (row height, header line height, avatar circle, badge width, aspect ratio on media cards) so content never jumps when data arrives.
- Reserve explicit `aspect-[16/9]` / `min-h-[...]` containers for charts, images, and async embeds.
- Respect `prefers-reduced-motion`: pulse/shimmer animations must become static muted placeholders under `motion-reduce:animate-none`.
- Avoid flashing spinners on sub-200ms operations (use lightweight CSS delay or RSC streaming defaults; avoid heavy blocking full-screen overlays for inline updates).
- Wrap async route segments with `loading.tsx` and granular `<Suspense>` boundaries around independently slow widgets so primary content renders immediately.

---

## 3. Distinguishing Empty State Variants

Never show a single ambiguous "No items found" message. Branch intentionally:

1. **First-use empty state (zero items in workspace):** explain what the resource is, why it matters, and provide the primary creation CTA (only if the user has permission to create—hide or explain gracefully for read-only roles).
2. **Filtered / search empty state (zero matches for active query):** show active filter context and a **"Clear filters"** button.
3. **Permission-restricted empty state:** clearly state access is required rather than pretending zero records exist.

```tsx
export function EmptyState({
  title,
  description,
  action,
  icon,
}: {
  readonly title: string;
  readonly description: string;
  readonly action?: React.ReactNode;
  readonly icon?: React.ReactNode;
}) {
  return (
    <div className="flex flex-col items-center justify-center rounded-lg border border-dashed border-border bg-surface-subtle/50 px-6 py-12 text-center">
      {icon ? (
        <div aria-hidden="true" className="mb-3 text-foreground-muted">
          {icon}
        </div>
      ) : null}
      <h2 className="text-base font-semibold text-foreground">{title}</h2>
      <p className="mt-1 max-w-sm text-sm text-foreground-muted">{description}</p>
      {action ? <div className="mt-5">{action}</div> : null}
    </div>
  );
}
```

---

## 4. Button & Mutation Pending States

- Keep button width stable when transitioning to loading state (avoid jarring horizontal layout shift) using inline spinner + label or `grid` stacked label overlay.
- Set `disabled` (or `aria-disabled="true"` when preserving keyboard focus for explanations) during submission to prevent accidental duplicate clicks.
- Never replace an entire page with a modal spinner when only one row/action is saving—scope pending feedback to the exact affected control or row.

---

## 5. Partial Failure Handling

When a dashboard loads 4 independent sections and 1 fails:
- Render the 3 successful sections normally.
- Show a localized error state + Retry button strictly inside the 1 failed section.
- Do **not** let one secondary analytics widget crash the entire page.

---

## 6. Anti-Patterns (Review Rejections)

- Rendering a blank white screen or `return null` while loading.
- Rendering "No invoices yet" when the API actually returned `500 Internal Server Error`.
- Showing a "Create invoice" CTA inside an empty state to a viewer who lacks `invoice:create` permission (leading to a 403 error).
- Full-page blocking spinner for minor background refetches or pagination transitions.
- Skeleton loaders whose heights diverge wildly from real rows (causing severe CLS).
- Unpaused shimmer animations ignoring `prefers-reduced-motion`.
