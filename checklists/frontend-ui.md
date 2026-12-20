# Frontend UI Quality Checklist

Run before merging customer-facing React / Next.js UI changes. Pair with [Accessibility (WCAG 2.2 AA)](./accessibility-wcag.md) and [Web Performance](./performance-web.md).

---

## Security `[BLOCKER]`

- [ ] No tokens, secrets, or session IDs stored in `localStorage`/`sessionStorage`.
- [ ] Zero raw HTML sinks (`dangerouslySetInnerHTML`, `innerHTML`, unvalidated `javascript:`/`data:` `href`s); rich text strictly sanitized with DOMPurify.
- [ ] Server-side auth/tenant checks verified inside RSC fetches, Route Handlers, and Server Actions (never rely on hidden buttons alone).
- [ ] Only genuinely public env vars use `NEXT_PUBLIC_` prefix.

## Four-State & Edge-Case Discipline `[HIGH]`

- [ ] **Loading state:** Dimension-matched skeleton (no layout shift / CLS jump or blank flicker).
- [ ] **Empty state:** Distinguishes first-time onboarding empty vs filtered zero-results with clear action CTA.
- [ ] **Error state:** Actionable human message, retry trigger, Error Boundary around async islands, correlation ID for fatal errors.
- [ ] **Success state:** Properly formatted via `Intl.NumberFormat` / `Intl.DateTimeFormat`, using `tabular-nums` on financial/metric columns.
- [ ] Long text, missing avatars, huge numbers, zero values, and multi-currency codes tested without overflow or truncation glitches.

## Forms & Mutations `[HIGH]`

- [ ] Client validation mirrors server Zod schema with clear inline field errors linked via `aria-describedby`.
- [ ] Submit button disables/shows spinner preserving width to prevent double-submits; user input preserved on server failure.
- [ ] Unsaved-changes guard on complex multi-field forms (CRM/ERP/invoice editors).
- [ ] Destructive actions require explicit confirmation modal describing impact (or provide undo).

## Design System, Responsive & Motion `[STANDARD]`

- [ ] Semantic design tokens used (zero stray hardcoded hex colors or random pixel spacing outside scale).
- [ ] Light and dark modes both verified with legible borders, contrast, and charts.
- [ ] Tested cleanly across mobile (`375px`), tablet (`768px`), laptop (`1280px`), and wide desktop (`1440px+`) with zero horizontal scroll bugs.
- [ ] URL state holds shareable filters, sort, active tabs, and pagination cursor.
- [ ] Animations limited to `transform`/`opacity`, interruptible, and respect `prefers-reduced-motion`.
