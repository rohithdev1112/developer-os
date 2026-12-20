# Forms & Validation Standards

> **Scope:** Production standards for accessible, strictly validated, resilient forms using React Hook Form + Zod and React 19 Form Actions (`useActionState`).  
> **Companion:** [typescript.md](./typescript.md), [accessibility.md](./accessibility.md), [error-handling.md](./error-handling.md), [security-frontend.md](./security-frontend.md).

---

## 1. Library Selection Matrix

| Form Profile | Recommended Approach |
|---|---|
| Simple 1–4 field form, progressive enhancement, server mutation | **React 19 `<form action>` + `useActionState`** + Zod on server |
| Complex multi-field/dynamic form, field arrays, dependent validation, wizards, dirty tracking, rich UX | **React Hook Form (RHF) + `@hookform/resolvers/zod`** |
| Search/filter bar driving a list | Uncontrolled/debounced URL `searchParams` form (not heavy RHF setup) |

**Remember:** Client-side validation is strictly for **UX**. The server **must** independently re-run Zod validation, business invariants, and authorization on every submission.

---

## 2. Schema-First Validation Rules

- Share canonical Zod schemas between client UX validation and server action/API validation whenever the rules match (`src/features/<domain>/schemas/`). Keep server-only async checks (uniqueness, tenant quota, balance verification) exclusively on the server.
- Trim string inputs explicitly (`z.string().trim()`), enforce explicit `.min()` / `.max()` lengths (aligned with DB column limits), and validate formats strictly (`email`, `uuid`, enums).
- **Money inputs:** accept localized string input, parse strictly into **integer minor units** (or decimal string) using deterministic string parsing—never `parseFloat(val) * 100` (which produces `19.99 * 100 === 1998.9999999999998`).
- **Coerce carefully:** prefer `z.coerce.number()` only with explicit `.finite()`, `.int()` (when applicable), and `.min()`/`.max()`, because `Number('') === 0`.

```ts
import { z } from 'zod';

export const CreateCustomerSchema = z.object({
  companyName: z.string().trim().min(2, 'Enter at least 2 characters.').max(120),
  billingEmail: z.string().trim().email('Enter a valid email address.').max(254),
  taxId: z.string().trim().max(40).optional().or(z.literal('')),
  paymentTermsDays: z.number().int().min(0).max(365),
});

export type CreateCustomerInput = z.infer<typeof CreateCustomerSchema>;
```

---

## 3. React Hook Form Production Pattern

```tsx
'use client';

import { zodResolver } from '@hookform/resolvers/zod';
import { useForm } from 'react-hook-form';
import { CreateCustomerSchema, type CreateCustomerInput } from '../schemas/customer.schema';
import { applyServerFieldErrors } from '@/lib/forms/server-errors';

export function CreateCustomerForm({
  onSubmitCustomer,
}: {
  readonly onSubmitCustomer: (
    values: CreateCustomerInput,
  ) => Promise<{ ok: true } | { ok: false; message: string; fieldErrors?: Record<string, readonly string[]> }>;
}) {
  const form = useForm<CreateCustomerInput>({
    resolver: zodResolver(CreateCustomerSchema),
    defaultValues: {
      companyName: '',
      billingEmail: '',
      taxId: '',
      paymentTermsDays: 30,
    },
    mode: 'onBlur', // Validate on blur first, then re-validate on change after submit
    reValidateMode: 'onChange',
  });

  const handleSubmit = form.handleSubmit(async (values) => {
    form.clearErrors('root');
    const result = await onSubmitCustomer(values);
    if (!result.ok) {
      if (result.fieldErrors) {
        applyServerFieldErrors(form.setError, result.fieldErrors);
      }
      form.setError('root', { message: result.message });
      return;
    }
    form.reset();
  });

  return (
    <form onSubmit={handleSubmit} noValidate className="space-y-5">
      {form.formState.errors.root?.message ? (
        <div role="alert" className="rounded-md border border-danger/30 bg-danger-subtle p-3 text-sm text-danger-foreground">
          {form.formState.errors.root.message}
        </div>
      ) : null}

      <div className="space-y-1.5">
        <label htmlFor="companyName" className="text-sm font-medium">
          Company name
        </label>
        <input
          id="companyName"
          type="text"
          autoComplete="organization"
          aria-invalid={Boolean(form.formState.errors.companyName)}
          aria-describedby={form.formState.errors.companyName ? 'companyName-error' : undefined}
          {...form.register('companyName')}
        />
        {form.formState.errors.companyName?.message ? (
          <p id="companyName-error" role="alert" className="text-sm text-danger">
            {form.formState.errors.companyName.message}
          </p>
        ) : null}
      </div>

      <button type="submit" disabled={form.formState.isSubmitting}>
        {form.formState.isSubmitting ? 'Creating…' : 'Create customer'}
      </button>
    </form>
  );
}
```

### Mandatory Form UX & Accessibility Rules
1. **Always set `noValidate`** on `<form>` so native browser tooltips do not clash with accessible custom inline errors.
2. **Associate every input with a visible `<label htmlFor>`** (never rely on placeholder text as a label).
3. **Wire `aria-invalid` and `aria-describedby`** linking each invalid input to its error message ID, plus optional helper text IDs.
4. **Use semantic `type` and `autoComplete` attributes** (`email`, `tel`, `url`, `current-password`, `new-password`, `one-time-code`, `organization`) and `inputMode="numeric"` / `"decimal"` for mobile keypads.
5. **Focus the first invalid field on failed submit** (RHF enables `shouldFocusError: true` by default; preserve it).
6. **Prevent duplicate submits:** disable submit buttons while `isSubmitting` / `isPending` AND enforce server-side idempotency on financial/order forms.
7. **Preserve user input on error:** never reset form values when a submission fails. Only call `form.reset()` after confirmed success.
8. **Warn on unsaved changes** (`formState.isDirty`) for long multi-field editors/wizards when navigating away.
9. **Never disable submit solely because the form is invalid** on complex forms—let users submit and immediately see/focus every field explaining what needs fixing (disabled submit buttons give zero explanation to keyboard/screen-reader users).
10. **Map server-side field errors cleanly** onto matching RHF fields + display a top-level `root` alert for global errors (e.g., 409 conflict, 429 rate limit, 500 unexpected error with `traceId`).

---

## 4. Field Security & Privacy

- Password fields: `type="password"`, never log values, allow paste (do **not** block paste on passwords/OTP), support password managers and WebAuthn (`autoComplete="webauthn"`).
- Never persist raw passwords, payment card PAN/CVV, or government IDs in `localStorage` draft caches. Use tokenized payment elements (e.g., Stripe Elements) so raw card data never touches app memory.
- Sanitize/neutralize any CSV formula injection vectors only at export boundary on the server; treat form inputs as plain text on display.

---

## 5. Anti-Patterns (Review Rejections)

- Relying only on HTML5 `required` or client Zod without server-side validation.
- Using `watch()` at the top of a large form component (triggers full-form re-renders per keystroke)—use `useWatch({ control, name })` in isolated leaf components.
- Clearing form values on failed submission.
- Using placeholders instead of `<label>` elements.
- Using `parseFloat(amount) * 100` for monetary form submissions.
- Trusting hidden `<input type="hidden" name="price" value="100" />` fields on the server.
