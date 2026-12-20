# Component Anatomy & Interactive State Matrix

> **Scope:** Structural anatomy, sizing, hit targets, state matrices, and accessible primitives for core design system components.  
> **Companion:** [design-tokens.md](./design-tokens.md) · [motion-microinteractions.md](./motion-microinteractions.md) · [accessibility-wcag.md](./accessibility-wcag.md)

---

## 1. Universal Interactive State Matrix (`MUST`)

Every interactive component defines **all 8 states** explicitly — never leave browser-default outlines or undefined hover/disabled styling:

| State | Visual Contract | Keyboard / Pointer Behavior |
|---|---|---|
| **Default** | Semantic resting tokens | Ready for interaction |
| **Hover** | Subtle luminance shift (`@media (hover: hover)` only) | Pointer only; never sticks on mobile tap |
| **Focus-visible** | `2px` solid ring (`--color-border-focus`), `2px` offset, `>= 3:1` | Shown on keyboard nav (`:focus-visible`), never suppressed with `outline: none` without replacement |
| **Active / Pressed** | Darker fill + subtle `scale(0.98)` on buttons | Instant feedback on pointer-down / `Space` / `Enter` |
| **Selected / Checked** | Distinct border/fill + icon indicator (not color alone) | `aria-selected` / `aria-checked` / `aria-pressed` |
| **Loading / Pending** | Inline spinner replacing leading icon, label preserved or swapped (`Saving...`), fixed width to prevent shift | `aria-busy="true"`, `disabled` (or `aria-disabled="true"` to keep focus), ignores duplicate submits |
| **Disabled** | Muted contrast + `cursor-not-allowed` | Prefer `aria-disabled="true"` inside toolbars/menus so screen-reader users can discover it and read why (via tooltip/hint) |
| **Error / Invalid** | Danger border + danger icon + linked error text | `aria-invalid="true"`, `aria-describedby` pointing to error ID |

---

## 2. Core Primitive Specifications

### A. Button
- **Variants:** `primary` (max 1 per viewport/panel focus area), `secondary` (neutral surface + border), `ghost` (transparent until hover, for dense toolbars), `danger` (destructive confirmation only — never casual toolbar clutter), `link` (inline text navigation).
- **Anatomy:** `[leadingIcon?] [label] [trailingIcon? | shortcutHint?]`
- **Sizes:** `sm` (`28–32px`), `md` (`36px` default), `lg` (`40–44px`), `icon` (square matching height, **mandatory `aria-label` + tooltip**).
- **Rules:**
  - Always set `type="button"` unless explicitly submitting a form (`type="submit"`).
  - Lock minimum width during `isLoading` so sibling buttons do not shift horizontally.
  - Truncate never — button labels should be concise verb + noun (`Create invoice`, `Save changes`, not `Submit`).

### B. Text Input / Select / Combobox
- **Anatomy:** `Label (required mark optional)` → `Optional description` → `Control [prefix? | value | clearBtn? | suffix/unit?]` → `Inline error OR helper text` (reserve `20px` min-height or animate cleanly).
- **Sizes:** Height matches Button (`36px` desktop default, `>= 40px` comfortable, `>= 16px` font size on `< 768px`).
- **Clear button:** Only for search/filter inputs; must have `aria-label="Clear search"` and return focus to the input on click.
- **Combobox (searchable select):** Mandatory for lists `> 10` items; keyboard arrows navigate options, `Enter` selects, `Escape` closes, supports async empty/loading/error states and server-side search for `> 100` items.

### C. Modal / Dialog vs Drawer (Slide-Over) vs Popover

| Pattern | When to Use | Focus & Close Rules |
|---|---|---|
| **Centered Dialog** | Focused decisions, short forms (`<= 6` fields), destructive confirmations | Traps focus, `role="dialog"` / `aria-modal="true"`, `Escape` closes (unless irreversible mid-flight), restores focus to trigger on close |
| **Alert Dialog** | Destructive / irreversible actions (Void Invoice, Delete Tenant) | `role="alertdialog"`, **does NOT close on backdrop click**, names exact entity & consequence, initial focus on `Cancel` (safe default) |
| **Drawer / Slide-Over** | Viewing/editing rich records alongside list context (CRM deal, invoice detail) | Preserves underlying scroll position, optional URL sync (`?selected=id`), dirty-state close guard |
| **Popover / Dropdown Menu** | Contextual actions, quick filters, date pickers | Anchored to trigger (`transform-origin`), portaled above clipping containers, closes on outside click or `Escape` |
| **Tooltip** | Clarifying icon-only buttons or truncated text | **Never** holds interactive links/buttons or critical required instructions; opens on hover AND focus (`aria-describedby`) |

### D. Badge / Status Pill
- **Anatomy:** `[semantic icon (12px) | status dot] [1–2 word label]`
- **Typography:** `12px`, `font-weight: 500`, `white-space: nowrap`, subtle border + tinted background (`--color-status-*-bg/border/text`).
- **Rules:** Never make a badge look clickable unless it actually triggers a filter/action (if clickable, render as `<button>` with hover + focus states).

### E. Avatar & Entity Stack
- Provide crisp initials fallback derived deterministically from name (with WCAG-verified foreground/background pairs), never blank broken `<img>` icons.
- Include `alt` text (`alt="Jordan Lee"`) or `alt=""` when adjacent text already displays the user's name.
- Overlapping avatar stacks cap at `3–5` visible avatars + `+N` count with accessible tooltip/popover listing remaining members.

### F. Card
- **Avoid nested card soup:** Cards inside cards with borders inside borders degrade scannability. Inside a card, separate sections with whitespace or subtle `border-subtle` dividers rather than another shadowed box.
- **Clickable cards:** Use the stretched-link pattern (`<a>` inside heading covering card via `::after`) so screen readers announce a concise link rather than reading 50 words of card content — keep secondary action buttons elevated above (`relative z-10`).

### G. Tabs
- Horizontal underline or segmented pill (`layoutId` shared indicator).
- **WAI-ARIA Tabs pattern:** `role="tablist"`, `role="tab"`, `role="tabpanel"`, `ArrowLeft`/`ArrowRight` (or `Up`/`Down` for vertical) moves focus with roving `tabindex`.
- Overflow behavior on narrow screens: horizontal scroll with gradient fade mask or collapse secondary tabs into a `More` menu — never wrap tabs onto two ragged rows.

---

## 3. Composition & Polymorphism Rules

- Built on headless accessible primitives (Radix UI, React Aria, Base UI, Ark UI) rather than hand-rolling focus traps, roving tabindex, or portal layering.
- Expose a clean slot/compound API (`<Dialog>`, `<Dialog.Trigger>`, `<Dialog.Content>`) with `className` override support (`tailwind-merge` + `cva`) and zero magic boolean prop explosions (`isSmallPrimaryRoundedWithIcon`).
- Forward refs cleanly (or accept React 19 `ref` prop) so tooltips, popovers, and focus managers compose reliably.
