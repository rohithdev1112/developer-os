# Visual Regression Testing

> **Purpose:** Catch unintended layout shifts, broken responsive grids, clipped typography, dark-mode contrast failures, and token regressions deterministically without flaky pixel diffs.

---

## 1. Tooling & Environment Pinning

- **Full-Page / Route Diffs:** Playwright `expect(page).toHaveScreenshot()` executed inside the **exact pinned Playwright Docker image** (same OS, Chromium version, font rendering, antialiasing across every developer & CI runner).
- **Isolated Component States (Design System):** Storybook + Chromatic / Playwright component snapshots covering every state matrix variant (`default`, `hover`, `focus-visible`, `disabled`, `loading`, `empty`, `error`, `success`).
- Never compare baseline screenshots generated on macOS against Linux CI — subpixel font hinting causes guaranteed false failures.

---

## 2. Determinism Rules (Zero False Diffs)

1. **Freeze Time & Data:** Use fixed seeded factory data (`2026-01-15T10:30:00Z`), never `Date.now()`, randomized avatars, or live API metrics.
2. **Disable/Freeze Motion:** Launch with `animations: 'disabled'` and `reducedMotion: 'reduce'` (also add a dedicated motion check for animated components outside static snapshots).
3. **Wait for Fonts & Media:** `await page.evaluate(() => document.fonts.ready)` and confirm images finished decoding (`complete && naturalWidth > 0`) before capture.
4. **Mask Truly Dynamic Content:** Mask only genuine volatile regions (video frame, live cursor, third-party map tiles); never mask half the page to hide layout bugs.
5. **Tight Thresholds:** Keep `maxDiffPixelRatio <= 0.01` (or `0.005` for design-system primitives). Large thresholds silently swallow clipped buttons and broken icons.

```ts
import { expect, test } from '@playwright/test';

test('billing dashboard renders accurately across viewports and themes', async ({ page }) => {
  await page.emulateMedia({ colorScheme: 'dark', reducedMotion: 'reduce' });
  await page.setViewportSize({ width: 1280, height: 800 });
  await page.goto('/billing/invoices');
  await page.evaluate(() => document.fonts.ready);
  await expect(page.getByRole('heading', { name: 'Invoices' })).toBeVisible();

  await expect(page).toHaveScreenshot('invoices-desktop-dark.png', {
    fullPage: true,
    animations: 'disabled',
    maxDiffPixelRatio: 0.005,
  });
});
```

---

## 3. Mandatory Viewport & State Matrix

| Dimension | Targets |
|---|---|
| Breakpoints | Mobile `375x812`, Tablet `768x1024`, Desktop `1280x800`, Wide `1440x900` |
| Theme Polarity | Light mode + Dark mode (critical surfaces & contrast boundaries) |
| Edge States | Empty zero-data state, long-string overflow (German/long tenant name), validation error state, loading skeleton |
| 3D / WebGL | Static non-WebGL poster fallback snapshot (GPU rendering differs across software rasterizers) |

---

## 4. Baseline Approval Workflow

- Treat baseline PNG updates like code changes: **human visual review** of the side-by-side diff is mandatory before committing updated snapshots.
- Never run `--update-snapshots` blindly in CI or to silence an unexpected failure without identifying why pixels moved.
- Store large snapshot archives cleanly (or use hosted diff storage like Chromatic / Argos) to avoid bloating git history.
