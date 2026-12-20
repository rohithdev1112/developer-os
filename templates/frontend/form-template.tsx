'use client';

import { useId, useState, type FormEvent, type ReactNode } from 'react';
import { z } from 'zod';
import { ApiClientError } from './api-client-template';

/**
 * Shared Zod schema mirroring server contract (UI validation improves UX;
 * server always re-validates authoritatively).
 */
export const resourceFormSchema = z
  .object({
    externalRef: z.string().trim().min(1, 'Reference code is required.').max(128),
    name: z.string().trim().min(2, 'Name must be at least 2 characters.').max(200),
    amountMajor: z
      .string()
      .trim()
      .regex(/^\d+(\.\d{1,2})?$/, 'Enter a valid non-negative amount (max 2 decimals).'),
    currency: z.string().trim().regex(/^[A-Z]{3}$/, 'Select a 3-letter ISO currency code.'),
  })
  .strict();

export type ResourceFormValues = z.infer<typeof resourceFormSchema>;

export interface ResourceSubmitPayload {
  readonly externalRef: string;
  readonly name: string;
  readonly amountMinor: number;
  readonly currency: string;
}

interface ResourceFormProps {
  readonly initialValues?: Partial<ResourceFormValues> | undefined;
  readonly submitLabel?: string | undefined;
  readonly onSubmit: (payload: ResourceSubmitPayload) => Promise<void>;
  readonly onCancel?: (() => void) | undefined;
}

type FieldErrors = Partial<Record<keyof ResourceFormValues, string>>;

/**
 * Converts a validated decimal string (e.g. "123.45") to integer minor units (12345)
 * using string arithmetic — zero floating-point rounding drift.
 */
function majorStringToMinorInt(value: string): number {
  const parts = value.split('.');
  const whole = parts[0] ?? '0';
  const fraction = (parts[1] ?? '').padEnd(2, '0').slice(0, 2);
  const minor = Number(`${whole}${fraction}`);
  if (!Number.isSafeInteger(minor) || minor < 0) {
    throw new RangeError('Amount exceeds supported range.');
  }
  return minor;
}

export function ResourceForm({
  initialValues,
  submitLabel = 'Save',
  onSubmit,
  onCancel,
}: ResourceFormProps): ReactNode {
  const formId = useId();
  const [values, setValues] = useState<ResourceFormValues>({
    externalRef: initialValues?.externalRef ?? '',
    name: initialValues?.name ?? '',
    amountMajor: initialValues?.amountMajor ?? '0.00',
    currency: initialValues?.currency ?? 'USD',
  });
  const [fieldErrors, setFieldErrors] = useState<FieldErrors>({});
  const [formError, setFormError] = useState<string | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);

  const updateField = <K extends keyof ResourceFormValues>(
    field: K,
    value: ResourceFormValues[K],
  ): void => {
    setValues((prev) => ({ ...prev, [field]: value }));
    setFieldErrors((prev) => {
      if (prev[field] === undefined) {
        return prev;
      }
      const next: FieldErrors = { ...prev };
      delete next[field];
      return next;
    });
  };

  const handleSubmit = async (event: FormEvent<HTMLFormElement>): Promise<void> => {
    event.preventDefault();
    if (isSubmitting) {
      return;
    }
    setFormError(null);

    const parsed = resourceFormSchema.safeParse(values);
    if (!parsed.success) {
      const nextErrors: FieldErrors = {};
      for (const issue of parsed.error.issues) {
        const key = issue.path[0] as keyof ResourceFormValues | undefined;
        if (key !== undefined && nextErrors[key] === undefined) {
          nextErrors[key] = issue.message;
        }
      }
      setFieldErrors(nextErrors);
      return;
    }

    setFieldErrors({});
    setIsSubmitting(true);
    try {
      await onSubmit({
        externalRef: parsed.data.externalRef,
        name: parsed.data.name,
        amountMinor: majorStringToMinorInt(parsed.data.amountMajor),
        currency: parsed.data.currency,
      });
    } catch (error: unknown) {
      if (error instanceof ApiClientError) {
        const mappedErrors: FieldErrors = {};
        for (const err of error.problem.errors ?? []) {
          if (err.field in values) {
            mappedErrors[err.field as keyof ResourceFormValues] = err.message;
          }
        }
        if (Object.keys(mappedErrors).length > 0) {
          setFieldErrors(mappedErrors);
        }
        setFormError(
          error.problem.requestId !== undefined
            ? `${error.problem.detail} (Ref: ${error.problem.requestId})`
            : error.problem.detail,
        );
      } else {
        setFormError('An unexpected error occurred while saving. Please try again.');
      }
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <form
      id={formId}
      onSubmit={(e) => void handleSubmit(e)}
      noValidate
      aria-busy={isSubmitting}
      className="space-y-5"
    >
      {formError !== null ? (
        <div
          role="alert"
          aria-live="assertive"
          className="rounded-md border border-destructive/40 bg-destructive/10 px-4 py-3 text-sm text-destructive"
        >
          {formError}
        </div>
      ) : null}

      <div className="space-y-1.5">
        <label htmlFor={`${formId}-ref`} className="block text-sm font-medium">
          Reference Code
        </label>
        <input
          id={`${formId}-ref`}
          name="externalRef"
          type="text"
          required
          autoComplete="off"
          value={values.externalRef}
          onChange={(e) => updateField('externalRef', e.target.value)}
          aria-invalid={fieldErrors.externalRef !== undefined}
          aria-describedby={fieldErrors.externalRef !== undefined ? `${formId}-ref-error` : undefined}
          className="w-full rounded-md border px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-ring"
        />
        {fieldErrors.externalRef !== undefined ? (
          <p id={`${formId}-ref-error`} className="text-xs text-destructive">
            {fieldErrors.externalRef}
          </p>
        ) : null}
      </div>

      <div className="space-y-1.5">
        <label htmlFor={`${formId}-name`} className="block text-sm font-medium">
          Name
        </label>
        <input
          id={`${formId}-name`}
          name="name"
          type="text"
          required
          value={values.name}
          onChange={(e) => updateField('name', e.target.value)}
          aria-invalid={fieldErrors.name !== undefined}
          aria-describedby={fieldErrors.name !== undefined ? `${formId}-name-error` : undefined}
          className="w-full rounded-md border px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-ring"
        />
        {fieldErrors.name !== undefined ? (
          <p id={`${formId}-name-error`} className="text-xs text-destructive">
            {fieldErrors.name}
          </p>
        ) : null}
      </div>

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <div className="space-y-1.5 sm:col-span-2">
          <label htmlFor={`${formId}-amount`} className="block text-sm font-medium">
            Amount
          </label>
          <input
            id={`${formId}-amount`}
            name="amountMajor"
            type="text"
            inputMode="decimal"
            required
            value={values.amountMajor}
            onChange={(e) => updateField('amountMajor', e.target.value)}
            aria-invalid={fieldErrors.amountMajor !== undefined}
            aria-describedby={fieldErrors.amountMajor !== undefined ? `${formId}-amount-error` : undefined}
            className="w-full rounded-md border px-3 py-2 text-sm tabular-nums focus:outline-none focus:ring-2 focus:ring-ring"
          />
          {fieldErrors.amountMajor !== undefined ? (
            <p id={`${formId}-amount-error`} className="text-xs text-destructive">
              {fieldErrors.amountMajor}
            </p>
          ) : null}
        </div>

        <div className="space-y-1.5">
          <label htmlFor={`${formId}-currency`} className="block text-sm font-medium">
            Currency
          </label>
          <select
            id={`${formId}-currency`}
            name="currency"
            value={values.currency}
            onChange={(e) => updateField('currency', e.target.value)}
            className="w-full rounded-md border px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-ring"
          >
            <option value="USD">USD</option>
            <option value="EUR">EUR</option>
            <option value="GBP">GBP</option>
            <option value="INR">INR</option>
          </select>
        </div>
      </div>

      <div className="flex items-center justify-end gap-3 pt-2">
        {onCancel !== undefined ? (
          <button
            type="button"
            onClick={onCancel}
            disabled={isSubmitting}
            className="rounded-md border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50"
          >
            Cancel
          </button>
        ) : null}
        <button
          type="submit"
          disabled={isSubmitting}
          className="rounded-md bg-primary px-4 py-2 text-sm font-medium text-primary-foreground hover:opacity-90 disabled:opacity-50"
        >
          {isSubmitting ? 'Saving…' : submitLabel}
        </button>
      </div>
    </form>
  );
}
