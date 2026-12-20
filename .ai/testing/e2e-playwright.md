# End-to-End Testing with Playwright

> **Purpose:** Fast, reliable, sharded browser E2E verification of critical user journeys, auth flows, cookies/CSRF, accessibility, and multi-tenant UI isolation.

---

## 1. Playwright Production Configuration Rules

```ts
// playwright.config.ts (reference baseline)
import { defineConfig, devices } from '@playwright/test';

export default defineConfig({
  testDir: './tests/e2e',
  fullyParallel: true,
  forbidOnly: Boolean(process.env.CI),
  retries: process.env.CI ? 1 : 0,
  workers: process.env.CI ? 4 : undefined,
  reporter: process.env.CI
    ? [['blob'], ['github']]
    : [['list'], ['html', { open: 'never' }]],
  timeout: 30_000,
  expect: { timeout: 10_000 },
  use: {
    baseURL: process.env.E2E_BASE_URL ?? 'http://127.0.0.1:3000',
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
    actionTimeout: 10_000,
    navigationTimeout: 15_000,
  },
  projects: [
    { name: 'setup', testMatch: /.*\.setup\.ts/ },
    {
      name: 'chromium',
      use: { ...devices['Desktop Chrome'], storageState: 'tests/e2e/.auth/user.json' },
      dependencies: ['setup'],
    },
    {
      name: 'firefox',
      use: { ...devices['Desktop Firefox'], storageState: 'tests/e2e/.auth/user.json' },
      dependencies: ['setup'],
    },
    {
      name: 'mobile-chrome',
      use: { ...devices['Pixel 7'], storageState: 'tests/e2e/.auth/user.json' },
      dependencies: ['setup'],
    },
  ],
});
```

---

## 2. Authentication & Multi-Tenant State Reuse

- Authenticate once per role/tenant in a `*.setup.ts` project (`tenantA-admin.json`, `tenantA-viewer.json`, `tenantB-admin.json`) and reuse via `storageState` instead of logging in through the UI before every test.
- Keep **one** dedicated unauthenticated spec (`auth.spec.ts`) testing login form validation, wrong password uniform message, MFA/SSO redirect, logout invalidation, and protected route redirect.
- Never commit `.auth/*.json` session files to git (add to `.gitignore`).

---

## 3. Locator & Waiting Discipline

- **Preferred locator hierarchy:** `getByRole` → `getByLabel` → `getByPlaceholder` → `getByText` → `getByTestId` (last resort).
- **Never use `page.waitForTimeout(ms)`.** Rely on web-first assertions (`await expect(locator).toBeVisible()`, `toHaveURL()`, `toHaveText()`).
- **Fail on console/page errors:** Register listeners in shared test fixture rejecting unexpected `pageerror` and React hydration warnings.
- **Seed state via API/DB, assert via UI:** Create prerequisite records via authenticated backend API call or test factory rather than clicking through 4 setup screens.

---

## 4. High-Value E2E Journey Checklist

Keep E2E focused on journeys whose breakage directly loses revenue, leaks data, or locks users out:
1. Signup / login / logout / session expiry / password reset flow.
2. Tenant isolation: authenticated Tenant A user navigating directly to Tenant B resource URL sees `404`/`403` (zero data leak).
3. RBAC gating: Viewer cannot access or trigger Admin mutations.
4. Core revenue/business workflow (e.g., create invoice → issue → verify PDF/status → record payment).
5. Form failure recovery: server `422`/`500` preserves entered input and displays accessible inline errors.
6. Accessibility smoke (`@axe-core/playwright`) asserting zero `critical` or `serious` violations on primary routes.
7. Keyboard-only modal/drawer/navigation sanity (`Tab`, `Enter`, `Escape` focus return).

---

## 5. CI Sharding & Diagnostics

- Shard large suites across CI runners: `--shard=1/4` through `--shard=4/4` and merge blob reports.
- Upload `trace.zip`, screenshots, and videos on failure with 7-day retention so developers debug locally via `npx playwright show-trace trace.zip` instead of re-running blindly.
- Never run Playwright E2E against shared mutable staging data without per-test tenant isolation and cleanup.
