# Input Validation & Boundary Parsing Standard

> **Scope:** Runtime schema validation for HTTP bodies/params/queries/headers, webhooks, queues, files, and env vars using Zod (TypeScript) and FormRequest/DTO validators (PHP).  
> **Companion Specs:** [api-design.md](./api-design.md) · [error-handling.md](./error-handling.md) · [config.md](./config.md) · [openapi.md](./openapi.md)

---

## 1. Core Invariants

1. **Parse, don't validate.** Transform untrusted `unknown` input into strictly typed, immutable, canonical domain values at the outermost boundary. Downstream services assume types are already trustworthy.
2. **Allow-list strictly (`.strict()`).** Reject unknown keys on request objects to block mass-assignment (`isAdmin`, `tenantId`, `role`, `price`, `status`). Never spread raw `req.body` into ORM create/update calls.
3. **Never trust client-supplied security fields.** `tenantId`, `userId`, `ownerId`, `createdBy`, `role`, `priceMinor`, `taxMinor`, and `status` transitions are derived server-side from verified session/token context and database records.
4. **Normalize deterministically.** Trim strings, lowercase emails, uppercase ISO-4217 currencies and ISO-3166 country codes, enforce Unicode NFC normalization on usernames/slugs/identifiers, and reject null bytes (`\u0000`).
5. **ReDoS & size defense.** Cap every string (`max`), array (`max`), map (`maxProperties`), and JSON nesting depth. Never write regexes with nested quantifiers; validate regex complexity with `recheck` or `safe-regex2`.

---

## 2. Reusable Primitives (Strict Zod)

```ts
import { z } from 'zod';

export const uuidSchema = z.string().uuid();

export const emailSchema = z
  .string()
  .trim()
  .toLowerCase()
  .max(254)
  .email();

export const currencyCodeSchema = z
  .string()
  .trim()
  .toUpperCase()
  .regex(/^[A-Z]{3}$/, 'Expected ISO-4217 3-letter currency code');

/** Exact integer minor units serialized as string to avoid IEEE-754 precision loss. */
export const minorUnitsStringSchema = z
  .string()
  .regex(/^(0|[1-9]\d{0,17})$/, 'Expected non-negative integer minor units');

/** Fixed-scale decimal string (up to 4 fractional digits) for unit prices / quantities. */
export const decimalStringSchema = z
  .string()
  .regex(/^\d{1,12}(\.\d{1,4})?$/, 'Expected positive decimal with at most 4 fractional digits');

export const isoDateSchema = z
  .string()
  .regex(/^\d{4}-\d{2}-\d{2}$/, 'Expected YYYY-MM-DD calendar date')
  .refine((val) => {
    const d = new Date(`${val}T00:00:00.000Z`);
    return !Number.isNaN(d.getTime()) && d.toISOString().startsWith(val);
  }, 'Invalid calendar date');

export const isoDateTimeSchema = z.string().datetime({ offset: true });

export const safeTextSchema = (max: number) =>
  z
    .string()
    .trim()
    .min(1)
    .max(max)
    .transform((s) => s.normalize('NFC'))
    .refine((s) => !s.includes('\u0000'), 'Null bytes are not permitted');

export const safeHttpsUrlSchema = z
  .string()
  .trim()
  .max(2048)
  .url()
  .refine((raw) => {
    const parsed = new URL(raw);
    return parsed.protocol === 'https:';
  }, 'Only HTTPS URLs are permitted');

export const createInvoiceRequestSchema = z
  .object({
    customerId: uuidSchema,
    currency: currencyCodeSchema,
    issueDate: isoDateSchema,
    dueDate: isoDateSchema,
    notes: safeTextSchema(2000).optional(),
    lines: z
      .array(
        z
          .object({
            productId: uuidSchema.optional(),
            description: safeTextSchema(500),
            quantity: decimalStringSchema,
            unitPriceMinor: minorUnitsStringSchema,
            taxCode: z.string().trim().min(1).max(32),
          })
          .strict(),
      )
      .min(1)
      .max(200),
  })
  .strict()
  .refine((data) => data.dueDate >= data.issueDate, {
    path: ['dueDate'],
    message: 'Due date cannot precede issue date.',
  });
```

---

## 3. Express Validation Middleware

Validate `params`, `query`, `body`, and required `headers` together, replacing parsed values on a typed `req.validated` container (avoid mutating Express 5's read-only `req.query` getter).

```ts
import type { Request, RequestHandler } from 'express';
import type { z } from 'zod';
import { Errors } from '../errors/app-error.js';

export interface RouteSchemas<
  TParams extends z.ZodTypeAny = z.ZodUnknown,
  TQuery extends z.ZodTypeAny = z.ZodUnknown,
  TBody extends z.ZodTypeAny = z.ZodUnknown,
  THeaders extends z.ZodTypeAny = z.ZodUnknown,
> {
  readonly params?: TParams;
  readonly query?: TQuery;
  readonly body?: TBody;
  readonly headers?: THeaders;
}

export function validateRequest<
  TParams extends z.ZodTypeAny,
  TQuery extends z.ZodTypeAny,
  TBody extends z.ZodTypeAny,
  THeaders extends z.ZodTypeAny,
>(schemas: RouteSchemas<TParams, TQuery, TBody, THeaders>): RequestHandler {
  return (req: Request, _res, next): void => {
    const fieldErrors: Array<{ field: string; code: string; message: string }> = [];

    const parsePart = <T extends z.ZodTypeAny>(
      partName: 'params' | 'query' | 'body' | 'headers',
      schema: T | undefined,
      value: unknown,
    ): z.infer<T> | undefined => {
      if (!schema) return undefined;
      const result = schema.safeParse(value);
      if (!result.success) {
        for (const issue of result.error.issues) {
          const suffix = issue.path.join('.');
          fieldErrors.push({
            field: suffix ? `${partName}.${suffix}` : partName,
            code: issue.code,
            message: issue.message,
          });
        }
        return undefined;
      }
      return result.data;
    };

    const params = parsePart('params', schemas.params, req.params);
    const query = parsePart('query', schemas.query, req.query);
    const body = parsePart('body', schemas.body, req.body);
    const headers = parsePart('headers', schemas.headers, req.headers);

    if (fieldErrors.length > 0) {
      next(Errors.validationFailed(fieldErrors));
      return;
    }

    req.validated = { params, query, body, headers };
    next();
  };
}
```

---

## 4. Non-HTTP Boundaries (Always Validate)

- **Queue job payloads:** Re-validate job envelopes with versioned Zod schemas (`schemaVersion: z.literal(1)`) inside workers before processing. Messages can sit across deploys.
- **Webhooks:** Verify HMAC signature over raw bytes *first*, then parse JSON with Zod schema.
- **External API responses:** Validate third-party payment/tax/shipping SDK payloads before writing to domain tables; fail loudly on contract drift.
- **Query string pollution:** Disable nested unbounded QS parsing (`app.set('query parser', 'simple')` or limit `qs` `depth: 2`, `arrayLimit: 50`).
- **Prototype pollution:** Reject `__proto__`, `constructor`, and `prototype` keys at the JSON parser/validator layer; use `Map` for arbitrary key dictionaries.
- **File uploads:** Never trust `Content-Type` header or filename extension. Inspect magic bytes (`file-type`), enforce size caps at the proxy and multer/busboy stream, sanitize filenames (store under random UUID keys).
- **MongoDB operator injection:** Validate every scalar strictly as `string`/`number`/`boolean` so `{ "$ne": null }` can never pass as a string field.

---

## 5. Failure Modes & Mitigations

| Failure Mode | Mitigation |
|---|---|
| `z.coerce.number()` accepts `""` as `0` | Use explicit `z.preprocess` or string-regex transform when empty string must be rejected. |
| `z.coerce.boolean()` treats `"false"` as `true` | Never use `z.coerce.boolean()` on query params; use `z.enum(['true', 'false']).transform((v) => v === 'true')`. |
| Unbounded array DoS (`lines: [100_000 items]`) | Enforce `.max(...)` on every array plus Express JSON body size limit (`100kb`). |
| Cross-field business rule missed | Combine schema `.superRefine()` for pure syntax rules with service-layer DB checks for stateful invariants. |
| Express `req.query` mutation throws in Express 5 | Store parsed inputs on `req.validated` instead of reassigning `req.query`. |
| SSRF via user-supplied webhook/avatar URLs | Require HTTPS, resolve DNS, block RFC 1918/loopback/link-local/metadata IPs (`169.254.169.254`) before connecting. |
