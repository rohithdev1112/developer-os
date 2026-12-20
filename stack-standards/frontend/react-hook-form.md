# React Hook Form Standard

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [Standards Index](../../.ai/standards/README.md).  
> **Canonical Module 3 References:** [forms.md](../../.ai/frontend/forms.md), [ui-ux/forms-ux.md](../../.ai/ui-ux/forms-ux.md), [accessibility.md](../../.ai/frontend/accessibility.md), [error-handling.md](../../.ai/frontend/error-handling.md), [security-frontend.md](../../.ai/frontend/security-frontend.md), [zod.md](./zod.md).  
> **Scope:** Operational execution blueprint for React Hook Form (RHF) + `@hookform/resolvers/zod` production forms covering architecture, server-error mapping, accessibility, submission safety, performance, and testing.

---

## 1. Folder Structure

```text
src/
├── lib/
│   └── forms/
│       └── server-errors.ts      # Maps typed server fieldErrors onto RHF setError + root error
├── components/
│   └── forms/                    # Shared accessible field wrappers (FormField, FieldError, Label)
└── features/<domain>/
    ├── components/
    │   ├── <action>-<entity>-form.tsx  # RHF 'use client' form component
    │   └── <entity>-field-array.tsx    # Isolated dynamic row subcomponent (useFieldArray)
    ├── schemas/
    │   └── <entity>.schema.ts    # Canonical Zod schemas shared with server actions/APIs
    └── __tests__/
        └── <action>-<entity>-form.test.tsx
```

- Shared form field primitives `MUST` centralize `<label>`, `aria-invalid`, `aria-describedby`, and `role="alert"` error wiring so accessibility never drifts across forms.
- Simple 1–4 field progressive-enhancement forms `SHOULD` prefer React 19 `<form action>` + `useActionState` per the decision matrix in [forms.md](../../.ai/frontend/forms.md); use RHF + Zod for complex, dynamic, wizard, dirty-tracked, or field-array forms.

## 2. Naming Convention

| Artifact | Convention | Example |
|---|---|---|
| Form component file | `<verb>-<entity>-form.tsx` | `create-customer-form.tsx` |
| Form component export | `<Verb><Entity>Form` | `CreateCustomerForm` |
| Schema & inferred type | `<Verb><Entity>Schema` / `<Verb><Entity>Input` | `CreateCustomerSchema` / `CreateCustomerInput` |
| Submit handler | `handleSubmit` (wrapping `form.handleSubmit`) | `handleSubmit` |
| External submit callback prop | `onSubmit<Entity>` | `onSubmitCustomer` |
| Field error element ID | `<fieldName>-error` | `billingEmail-error` |
| Field help element ID | `<fieldName>-hint` | `taxId-hint` |
| Server error mapper | `applyServerFieldErrors` | `src/lib/forms/server-errors.ts` |

- Field names inside `register()` / `Controller` `MUST` match exact canonical Zod schema keys — never rename fields ad hoc between schema and server payload.

## 3. Architecture

- **Schema-first resolver:** Every RHF form `MUST` bind validation through `@hookform/resolvers/zod` against the canonical feature Zod schema defined in `schemas/` (see [zod.md](./zod.md)). Inline ad-hoc regex rules inside `register()` options `MUST NOT` duplicate schema logic.
- **Explicit defaults:** `useForm` `MUST` supply complete, deterministic `defaultValues` matching the schema's input shape so inputs never flip between uncontrolled and controlled.
- **Validation timing:** Forms `SHOULD` default to `mode: 'onBlur'` and `reValidateMode: 'onChange'` to avoid harassing users while typing initial values while still clearing errors immediately upon correction.
- **Preserve input on failure:** `form.reset()` `MUST` be called **only** after confirmed server success. Failed submissions `MUST` preserve all user-entered values.
- **Server error mapping:** Every form submission handler `MUST` clear previous `root` errors before submit, map returned server `fieldErrors` onto matching RHF fields via `applyServerFieldErrors`, and surface non-field errors (`409`, `429`, `500` with `traceId`) in a `role="alert"` root banner.
- **Submittable validation UX:** Complex forms `MUST NOT` disable the submit button solely because the form is invalid — allow submission so users immediately receive focus on the first invalid field and clear error descriptions. Disable submit strictly during `isSubmitting` / pending flight to prevent double submits.
- **Unsaved changes guard:** Long multi-field editors and wizards `SHOULD` warn users before navigation when `formState.isDirty` is true.
- **Dynamic field arrays:** Repeating line items (e.g., invoice rows) `MUST` use `useFieldArray` keyed strictly by `field.id` (never array `index`).
- **Accessible form contract:** Every `<form>` `MUST` set `noValidate`; every input `MUST` pair with a visible `<label htmlFor>` (never placeholder-only labels), appropriate `type`/`autoComplete`/`inputMode`, `aria-invalid`, and `aria-describedby` linking hint/error IDs per [ui-ux/forms-ux.md](../../.ai/ui-ux/forms-ux.md) and [accessibility.md](../../.ai/frontend/accessibility.md). Preserve RHF's `shouldFocusError: true` default.

## 4. Security Rules

- **Client validation is UX only:** Every form endpoint (Server Action or API route) `MUST` independently re-validate input with Zod, check business invariants, and enforce authorization per [security/api-security.md](../../.ai/security/api-security.md).
- **Idempotency on critical submissions:** Payment, order, invoice-issue, and irreversible mutation forms `MUST` pair submit-button pending locks with server-enforced idempotency keys to neutralize duplicate POSTs (double click, network retry, tab replay).
- **No trusted hidden fields:** `userId`, `tenantId`, `role`, `price`, `taxRate`, `discount`, or authoritative `status` `MUST NOT` be submitted as trusted hidden inputs.
- **Sensitive field hygiene:** Password inputs `MUST` use `type="password"`, allow paste (never block paste on passwords or OTPs), support password managers (`autoComplete="current-password"` / `"new-password"` / `"one-time-code"` / `"webauthn"`), and `MUST NOT` be logged or persisted in draft storage.
- **Payment & regulated data:** Raw card PAN/CVV or government IDs `MUST NOT` enter RHF state or `localStorage` draft caches; use tokenized hosted elements per [security/payment-pci.md](../../.ai/security/payment-pci.md).
- **Safe money entry:** Monetary fields `MUST` accept validated string input converted deterministically to integer minor units — never `parseFloat(val) * 100`.
- **Safe error text:** Root and field errors `MUST` render as plain escaped JSX text — never inject server HTML messages.

## 5. Performance Rules

- **Zero top-level `watch()`:** Calling `form.watch()` at the root of a large form triggers full-form re-renders on every keystroke. Dependent displays (live totals, conditional fields) `MUST` isolate subscriptions via `useWatch({ control, name })` inside focused leaf subcomponents.
- **Subscribe selectively to `formState`:** Destructure only needed `formState` properties (or use `useFormState({ control })` in leaf components) so RHF's proxy subscription avoids unnecessary re-renders.
- **Uncontrolled first:** Prefer `register()` for native inputs; reserve `Controller` strictly for controlled third-party UI widgets (comboboxes, date pickers, switches).
- **Field-array isolation:** Memoize/isolate row subcomponents in large dynamic tables/invoices so editing one row's quantity does not re-render unrelated rows.
- **Memoized heavy resolvers / async checks:** Expensive cross-field calculations belong on blur/submit or in debounced server validation — never trigger synchronous network requests on every keystroke.
- **Bundle efficiency:** Split multi-step wizard steps lazily when steps embed heavy pickers or rich editors.

## 6. Testing Rules

Follow [frontend/testing.md](../../.ai/frontend/testing.md) and [forms.md](../../.ai/frontend/forms.md):

| Scenario | Tooling | Mandatory Assertion |
|---|---|---|
| Schema validation error | Vitest + RTL (`userEvent`) | Invalid inputs show accessible error via `role="alert"`, set `aria-invalid="true"`, block callback, preserve user input |
| Focus management | Vitest + RTL | First invalid field receives focus on failed submit |
| Server field & root error mapping | Vitest + RTL + MSW | Field-level 422 errors map to exact inputs; global 409/429/500 renders root alert with preserved values |
| Duplicate submit protection | Vitest + RTL | Submit button disabled while `isSubmitting`; handler called once under rapid double-click |
| Success reset flow | Vitest + RTL | `form.reset()` runs strictly after confirmed server success |
| Dynamic field arrays | Vitest + RTL | Add/remove/reorder rows preserve exact sibling values (`field.id` keys) |
| Accessibility | Playwright + `@axe-core/playwright` | Every control has associated label, zero serious/critical WCAG 2.2 AA violations |

- Tests `MUST` interact via `userEvent` and query controls via `getByLabelText` / `getByRole` — never internal RHF refs or `fireEvent`.

## 7. Code Review Checklist

- [ ] RHF appropriate for form complexity (vs simpler `useActionState` or URL search form).
- [ ] Bound via `zodResolver` to shared canonical schema with complete `defaultValues`.
- [ ] `<form noValidate>` set; every field has visible `<label htmlFor>`, `aria-invalid`, `aria-describedby`, and `role="alert"` error text.
- [ ] Semantic `type`, `autoComplete`, and `inputMode` attributes configured; password/OTP paste allowed.
- [ ] Submit button disabled only during `isSubmitting` (not solely for invalid state on complex forms).
- [ ] Failed submission preserves user input and maps both server `fieldErrors` and `root` errors cleanly.
- [ ] `form.reset()` invoked strictly after confirmed server success.
- [ ] No top-level `form.watch()` in large forms (`useWatch` isolated to leaves).
- [ ] `useFieldArray` rows keyed strictly by `field.id`.
- [ ] Zero raw card/password drafts in `localStorage` and zero `parseFloat * 100` money parsing.

## 8. Common Mistakes

| Mistake | Impact | Required Fix |
|---|---|---|
| Calling `watch()` at top of large form | Full-form re-renders on every keystroke | Extract leaf component using `useWatch` |
| Resetting form inside `finally` or on error | Destroys user's entered data after transient failure | Reset strictly after confirmed `ok: true` response |
| Disabling submit when `!isValid` on complex forms | Zero feedback to keyboard/screen-reader users | Keep submit clickable; let validation focus/explain errors |
| Using placeholder instead of `<label>` | Fails WCAG 2.2 AA; label disappears on input | Render persistent `<label htmlFor>` |
| Keying `useFieldArray` rows by array `index` | Corrupts row values/errors after delete/reorder | Key strictly by `field.id` |
| Omitting `noValidate` on `<form>` | Native browser bubbles clash with accessible errors | Always set `noValidate` |
| Trusting client Zod alone without server re-validation | Trivial bypass via direct HTTP POST | Re-validate identically on server with auth/RBAC |
| Using `parseFloat(amount) * 100` for currency | Silent floating-point rounding defects | Use deterministic string-to-minor-unit parser |

## 9. AI Instructions

1. **Inspect existing form components first:** Read [forms.md](../../.ai/frontend/forms.md), `src/components/forms/`, and `src/lib/forms/server-errors.ts` before creating new forms.
2. **Enforce schema-first RHF:** Always pair `useForm` with `zodResolver` referencing the feature's shared schema, explicit `defaultValues`, `mode: 'onBlur'`, `reValidateMode: 'onChange'`, and `noValidate`.
3. **Bake in accessibility & server errors on pass one:** Never emit unlabeled inputs, missing `aria-invalid`/`aria-describedby`, or unhandled server errors — wire `applyServerFieldErrors` and `root` alerts directly.
4. **Protect performance:** Never place bare `watch()` at the top of multi-field forms; use `useWatch` in isolated subcomponents and `field.id` keys for `useFieldArray`.
5. **Respect security rules:** Never add trusted hidden `tenantId`/`price` fields, never persist sensitive drafts, and never disable paste on password/OTP inputs.
6. **Generate behavior tests:** Write RTL + `userEvent` tests asserting validation errors, input preservation, focus, server error mapping, and double-submit protection.

## 10. Production Checklist

- [ ] Every form independently re-validated and authorized on the server.
- [ ] All `<form>` tags include `noValidate`; axe-core reports zero serious/critical label/ARIA violations.
- [ ] Password/OTP/payment fields obey browser autofill, paste allowance, and non-persistence rules.
- [ ] Submit pending lock and server-side idempotency verified on financial/order/destructive forms.
- [ ] Server `422` field errors and `409`/`429`/`500` root errors verified with preserved user inputs.
- [ ] Unsaved-changes warning active on long multi-field editors and multi-step wizards.
- [ ] `useFieldArray` add/remove/reorder flows tested with stable `field.id` keys.
- [ ] Zero top-level `watch()` performance regressions on large forms.
- [ ] Monetary conversions verified against floating-point edge cases (`19.99`, `0.1 + 0.2`, negatives).
