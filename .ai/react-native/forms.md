# React Native: Forms, Validation & Keyboard Architecture

> **Purpose:** Production form engineering using React Hook Form + Zod, accessible validation states, keyboard avoidance across iOS/Android edge-to-edge, currency/numeric input precision, and double-submit prevention.  
> **Companions:** [error-handling.md](./error-handling.md), [responsive.md](./responsive.md), [theme.md](./theme.md), [api.md](./api.md).

---

## 1. Stack Standard

- **State & validation:** `react-hook-form` + `@hookform/resolvers/zod` + `zod` (reuse shared domain schemas between client validation and API DTO checks).
- **Never mirror every keystroke into React state** via `useState` on large forms (causes re-render jank on low-end Android). Use uncontrolled/ref-driven `Controller` bindings from `react-hook-form`.
- **Server-side validation remains authoritative.** Client validation improves UX; backend must re-validate every payload and return field-level RFC 9457 `errors[]`.

---

## 2. Typed Form + Server Field Error Mapping

```tsx
// src/features/auth/components/SignInForm.tsx
import React, { useRef } from 'react';
import { TextInput, View } from 'react-native';
import { Controller, useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { z } from 'zod';
import { ApiError } from '@/shared/api/errors';
import { Button, FieldError, Label, StyledTextInput } from '@/shared/ui';

export const SignInSchema = z.object({
  email: z.string().trim().toLowerCase().email('Enter a valid email address'),
  password: z.string().min(1, 'Password is required'),
});

export type SignInValues = z.infer<typeof SignInSchema>;

interface SignInFormProps {
  onSubmit: (values: SignInValues) => Promise<void>;
}

export function SignInForm({ onSubmit }: SignInFormProps) {
  const passwordRef = useRef<TextInput>(null);
  const {
    control,
    handleSubmit,
    setError,
    formState: { errors, isSubmitting },
  } = useForm<SignInValues>({
    resolver: zodResolver(SignInSchema),
    mode: 'onTouched',
    defaultValues: { email: '', password: '' },
  });

  const submit = handleSubmit(async (values) => {
    try {
      await onSubmit(values);
    } catch (err) {
      if (err instanceof ApiError && err.fieldErrors?.length) {
        for (const fe of err.fieldErrors) {
          if (fe.field === 'email' || fe.field === 'password') {
            setError(fe.field, { type: 'server', message: fe.message });
          }
        }
        return;
      }
      setError('root', {
        type: 'server',
        message: err instanceof ApiError ? err.title : 'Unable to sign in. Please try again.',
      });
    }
  });

  return (
    <View style={{ gap: 16 }}>
      <Controller
        control={control}
        name="email"
        render={({ field: { onChange, onBlur, value } }) => (
          <View>
            <Label nativeID="email-label">Email</Label>
            <StyledTextInput
              accessibilityLabelledBy="email-label"
              autoCapitalize="none"
              autoComplete="email"
              autoCorrect={false}
              keyboardType="email-address"
              textContentType="username"
              returnKeyType="next"
              submitBehavior="submit"
              onSubmitEditing={() => passwordRef.current?.focus()}
              onBlur={onBlur}
              onChangeText={onChange}
              value={value}
              invalid={Boolean(errors.email)}
            />
            {errors.email ? <FieldError message={errors.email.message} /> : null}
          </View>
        )}
      />

      <Controller
        control={control}
        name="password"
        render={({ field: { onChange, onBlur, value } }) => (
          <View>
            <Label nativeID="password-label">Password</Label>
            <StyledTextInput
              ref={passwordRef}
              accessibilityLabelledBy="password-label"
              autoCapitalize="none"
              autoComplete="current-password"
              textContentType="password"
              secureTextEntry
              returnKeyType="go"
              onSubmitEditing={submit}
              onBlur={onBlur}
              onChangeText={onChange}
              value={value}
              invalid={Boolean(errors.password)}
            />
            {errors.password ? <FieldError message={errors.password.message} /> : null}
          </View>
        )}
      />

      {errors.root ? <FieldError message={errors.root.message} role="alert" /> : null}

      <Button label="Sign in" loading={isSubmitting} disabled={isSubmitting} onPress={submit} />
    </View>
  );
}
```

---

## 3. Keyboard & Focus Ergonomics

- **Use `react-native-keyboard-controller`** (preferred over core `KeyboardAvoidingView`, which diverges sharply under Android 15 edge-to-edge and `adjustResize`). Wrap screens with `KeyboardAwareScrollView` and sticky footers with `KeyboardStickyView`.
- **Autofill & OS password managers:** Always set paired `autoComplete` (Android/web) and `textContentType` (iOS) (`email`, `oneTimeCode`, `newPassword`, `streetAddressLine1`, `creditCardNumber`).
- **Focus chaining:** Set `returnKeyType="next"` + `submitBehavior="submit"` (replaces deprecated `blurOnSubmit={false}`) and forward `ref`s to the next input; final input submits form.
- **Tap-outside dismissal:** Use `keyboardShouldPersistTaps="handled"` on every `ScrollView`/`FlatList` containing inputs so tapping a Submit button fires on first tap instead of merely dismissing the keyboard.

---

## 4. Sensitive Inputs & Financial Precision

- **Currency / Quantity Fields:** Parse user input strings into **integer minor units** (cents/paise) using deterministic string parsing — **never** `parseFloat(val) * 100` (IEEE-754 bug: `19.99 * 100 === 1998.9999999999998`).
- **OTP / PIN / Secrets:** Set `autoCorrect={false}`, `spellCheck={false}`, `textContentType="oneTimeCode"` for SMS OTPs, and never persist password/CVV drafts to disk or analytics breadcrumbs.
- **Screen-Reader Support:** Associate labels with inputs (`accessibilityLabel` / `accessibilityLabelledBy`), announce errors with `accessibilityLiveRegion="polite"` (Android) / `role="alert"`, and expose invalid state via `accessibilityState={{ invalid: true }}`.

---

## 5. Multi-Step Forms, Drafts & Double-Submit Protection

- **Idempotent submission:** Disable Submit immediately while `isSubmitting` is true **and** generate an `Idempotency-Key` per draft attempt for checkout/billing/booking submissions.
- **Unsaved changes guard:** Intercept back gesture/navigation (`usePreventRemove` / `beforeRemove`) when `formState.isDirty` on high-effort multi-step forms; confirm discard explicitly.
- **Draft persistence:** Persist **non-sensitive** form drafts (debounced 500ms) in MMKV keyed by `userId + formKey`; purge on successful submit or logout. Never persist passwords, card numbers, SSNs, or health PHI in unencrypted draft storage.
- **Dynamic font scaling:** Test every form at `fontScale = 1.5–2.0` (see [responsive.md](./responsive.md)) so labels, error messages, and inline prefix/suffix icons never truncate or overlap.
