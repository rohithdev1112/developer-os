# Frontend Testing Standards

> **Scope:** Testing pyramid, Vitest + React Testing Library unit/integration testing, MSW network mocking, Playwright E2E + accessibility verification, visual regression, and CI determinism.  
> **Companion:** [accessibility.md](./accessibility.md), [components.md](./components.md), [forms.md](./forms.md), [security-frontend.md](./security-frontend.md).

---

## 1. Frontend Testing Pyramid

Invest effort proportional to confidence and feedback speed:

| Layer | Tooling | What to Test | Target Weight |
|---|---|---|---|
| **Unit** | **Vitest** | Pure domain utils, Zod schemas, currency/date formatters, URL/security sanitizers, reducers | ~40% |
| **Component / Integration** | **Vitest + React Testing Library (RTL) + MSW** | User workflows, form validation/submission, 4 UI states (loading/empty/error/success), keyboard interaction, conditional RBAC rendering | ~45% |
| **End-to-End (E2E) + A11y** | **Playwright + `@axe-core/playwright`** | Critical journeys (auth, billing/checkout, core CRUD, tenant isolation, redirects) across real browser engines | ~15% |

**Golden Rule:** Test **observable user behavior**, never implementation details (no asserting internal state variables, hook call counts, class names, or component instances).

---

## 2. Unit & Component Testing (Vitest + RTL)

### 2.1 Query Priority (Accessible-First)
Always query elements the way users and assistive tech locate them:
1. `getByRole` (with `{ name: /.../i }`) — **default choice**
2. `getByLabelText` — form controls
3. `getByPlaceholderText` / `getByText` — non-interactive content
4. `getByDisplayValue` — filled form inputs
5. `getByTestId` — **last resort** strictly for non-semantic containers (canvas, chart wrapper)

### 2.2 Interaction & Async Rules
- Use `@testing-library/user-event` (`const user = userEvent.setup();`) instead of `fireEvent` so real focus, blur, keyboard, and pointer sequences run.
- Use `findBy*` (or `waitFor`) for async state transitions—never `setTimeout` sleeps.
- Reset DOM, mocks, and MSW handlers cleanly between tests (`afterEach`).
- Use **MSW (Mock Service Worker)** at the network boundary instead of mocking `fetch`, Axios, or TanStack Query internals—this tests serialization, error parsing, status codes, and retries together.

```tsx
import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, expect, it, vi } from 'vitest';
import { CreateCustomerForm } from './create-customer-form';

describe('CreateCustomerForm', () => {
  it('shows accessible validation errors and preserves input on invalid email', async () => {
    const user = userEvent.setup();
    const onSubmitCustomer = vi.fn();

    render(<CreateCustomerForm onSubmitCustomer={onSubmitCustomer} />);

    await user.type(screen.getByLabelText(/company name/i), 'Acme Corp');
    await user.type(screen.getByLabelText(/billing email/i), 'not-an-email');
    await user.click(screen.getByRole('button', { name: /create customer/i }));

    expect(await screen.findByText(/enter a valid email address/i)).toBeInTheDocument();
    expect(screen.getByLabelText(/company name/i)).toHaveValue('Acme Corp');
    expect(screen.getByLabelText(/billing email/i)).toHaveAttribute('aria-invalid', 'true');
    expect(onSubmitCustomer).not.toHaveBeenCalled();
  });
});
```

### 2.3 Security & Edge-Case Tests
- Unit test **all** sanitization/redirect/security helpers (`sanitizeReturnTo`, `sanitizeExternalUrl`, DOMPurify wrappers) against adversarial payloads (`javascript:`, `//evil.com`, `\/evil.com`, `<img onerror=alert(1)>`).
- Unit test money/tax/discount calculations for exact minor-unit integer rounding edge cases (`0.1 + 0.2`, negative discounts, zero totals).
- Test all 4 states of data views: loading, empty (first-use vs filtered), error (500 + Retry), and success.

---

## 3. Playwright E2E Standards

1. **Test critical business paths only** (login/MFA, sign-out cache clearing, create→edit→archive flows, checkout/payment confirmation, forbidden 403 boundary, tenant switch isolation, responsive mobile nav).
2. **Isolate test data:** seed/create unique per-test entities or run against dedicated ephemeral CI databases—never rely on shared mutable order between tests.
3. **Zero arbitrary sleeps:** never use `page.waitForTimeout(2000)`. Use web-first assertions (`await expect(locator).toBeVisible()`) and explicit network/state waits.
4. **Automated Accessibility Gate:** run `@axe-core/playwright` (`AxeBuilder`) on every primary route and interactive modal state, failing CI on `serious` / `critical` WCAG 2.2 AA violations.
5. **Check console & network hygiene:** fail E2E tests on unexpected `console.error`, uncaught `pageerror`, or unintended `5xx` responses.
6. **Artifacts on failure:** retain Playwright trace, screenshot, and video (`trace: 'on-first-retry'`, `screenshot: 'only-on-failure'`) for fast flake triage.
7. **Cross-browser matrix:** run Chromium on every PR; run Firefox + WebKit (and mobile viewport emulation) on nightly/release pipelines.

---

## 4. Test Hygiene & Flake Prevention

- **Determinism:** freeze time (`vi.useFakeTimers()` / `page.clock`) and seed pseudo-randomness where UI depends on timestamps or durations.
- **No snapshot spam:** reserve snapshots only for tiny serialized outputs (error envelopes, generated headers). Never snapshot large DOM trees or HTML blobs.
- **Coverage philosophy:** target high coverage (~85%+) on `lib/`, `schemas/`, `utils/`, and critical form/auth flows rather than chasing 100% vanity coverage on trivial icon wrappers.
- **Typecheck test files** as part of `tsc --noEmit` so mocks never drift silently from production DTOs.

---

## 5. Anti-Patterns (Review Rejections)

- Testing mock return values instead of real component behavior.
- Querying by fragile CSS selectors (`.mt-4 > div:nth-child(2)`) or overusing `data-testid`.
- Using `waitForTimeout` / `sleep` to hide race conditions.
- Skipping cleanup leaving leaked MSW handlers, fake timers, or global spies affecting sibling tests.
- Ignoring skipped (`it.skip`) or flaky tests indefinitely without a tracked ticket and root-cause fix.
- Mocking authorization or omitting E2E checks for unauthorized/cross-tenant access paths.
