# Zod Standard (Runtime Schema Validation)

> **Base Contract:** Inherits [base-contract.md](../../.ai/standards/base-contract.md) and [Standards Index](../../.ai/standards/README.md).  
> **Canonical Module 3 References:** [forms.md](../../.ai/frontend/forms.md), [frontend/typescript.md](../../.ai/frontend/typescript.md), [api-layer.md](../../.ai/frontend/api-layer.md), [security/api-security.md](../../.ai/security/api-security.md), [backend/validation.md](../../.ai/backend/validation.md), [standards/env-config-standards.md](../../.ai/standards/env-config-standards.md).  
> **Scope:** Operational execution blueprint for Zod runtime validation at every frontend trust boundary (HTTP payloads, forms, URL `searchParams`, env vars, Web Storage, `postMessage`, WebSockets, and Server Action inputs).

---

## 1. Folder Structure

```text
src/
├── env.ts                        # Boot-time Zod schemas for server & NEXT_PUBLIC_* env vars
├── lib/
│   └── schemas/
│       ├── primitives.ts         # Reusable base schemas (UUID, Email, SafeUrl, MinorUnitMoney, IsoDate)
│       └── pagination.ts         # Shared cursor/page/sort query-param schemas
└── features/<domain>/
    ├── schemas/
    │   ├── <entity>.schema.ts    # Canonical DTO, create/update input, and list-filter schemas
    │   └── <entity>.schema.test.ts
    └── server/                   # Reuses client-safe schemas + adds server-only async invariants
```

- Shared Zod schemas `MUST` reside in `src/features/<domain>/schemas/` with zero server-only imports (no DB, `fs`, or secret env references) so both client UX and server actions share a single contract.
- Cross-feature primitive schemas (UUIDs, emails, safe URLs, pagination cursors, integer minor-unit money) `SHOULD` live in `src/lib/schemas/`.
- Schemas `MUST` export both the schema constant and its inferred TypeScript type (`z.infer` / `z.input` when transforms exist).

## 2. Naming Convention

| Artifact | Convention | Example |
|---|---|---|
| Schema file | `<entity>.schema.ts` | `invoice.schema.ts` |
| Object/validation schema | `<Name>Schema` (`PascalCase` + `Schema`) | `CreateInvoiceSchema`, `InvoiceDtoSchema` |
| Inferred output type | `<Name>` or `<Name>Dto` | `InvoiceDto` |
| Inferred input type (with transforms) | `<Name>Input` | `CreateInvoiceInput` |
| List query-param schema | `<Entity>ListParamsSchema` | `InvoiceListParamsSchema` |
| Reusable primitive schema | `<Noun>Schema` | `SafeExternalUrlSchema`, `MinorUnitAmountSchema` |
| Error formatter helper | `formatZodFieldErrors` | `src/lib/forms/server-errors.ts` |

- Suffixing every runtime schema with `Schema` `MUST` be applied consistently so reviewers immediately distinguish runtime validators from erased TypeScript types.
- Domain validation messages `SHOULD` be concise, user-safe, and actionable (e.g., `'Enter a valid email address.'`) without exposing DB schema details or regex internals.

## 3. Architecture

- **Single source of truth:** DTO and input types `MUST` be inferred from Zod schemas (`z.infer` / `z.output` / `z.input`). Parallel hand-written interfaces duplicating a Zod schema `MUST NOT` be created.
- **Boundary-first parsing:** Every untrusted runtime source `MUST` pass through Zod immediately at ingress before reaching domain logic or UI state:
  - HTTP JSON responses (`api-client.ts` / `queryFn`)
  - Server Action arguments & Route Handler bodies/params/queries
  - Next.js `params` & URL `searchParams` (with `.catch()` safe defaults for invalid browse filters)
  - Boot-time environment variables (`src/env.ts`)
  - Web Storage persisted UI preferences (`localStorage` / `sessionStorage`)
  - `postMessage` events & incoming WebSocket frames
- **`safeParse` vs `parse`:** Use `safeParse` on user-facing forms, URL params, Server Actions, storage reads, and external messages where graceful recovery or structured errors are required. Reserve `parse` strictly for fail-fast boot checks (e.g., `env.ts`) or internal assertions where throwing immediately is desired.
- **Input vs output separation:** When schemas apply `.transform()`, `.trim()`, or `.default()`, export both `z.input<typeof S>` (raw form/query shape) and `z.output<typeof S>` (validated domain shape) explicitly.
- **Explicit bounds everywhere:** Strings `MUST` declare `.trim()` (where appropriate) plus explicit `.min()`/`.max()` limits aligned with DB column lengths; arrays `MUST` declare `.max()` bounds; numbers `MUST` declare `.finite()`, `.int()` (when applicable), and `.min()`/`.max()`.
- **Exact object contracts:** Mutation input schemas `SHOULD` use strict unknown-key rejection (`.strict()` / `z.strictObject()`) so mass-assignment/unexpected fields fail closed. Response DTO schemas `SHOULD` strip/pick explicit expected fields so newly added internal backend fields never leak accidentally into Client Components or UI state.
- **Discriminated unions:** API envelopes, webhook events, and polymorphic payloads `MUST` use `z.discriminatedUnion('<tag>', [...])` for clarity, speed, and tight error messages.
- **Client vs server validation split:** Structural format rules live in shared schemas; async business rules (uniqueness, tenant quota, balance sufficiency, RBAC state checks) `MUST` run exclusively on the server.
- **Version awareness:** Verify installed Zod major version (v3 vs v4) in `package.json` and use consistent APIs (avoid mixing deprecated error/object methods inconsistently across modules).

## 4. Security Rules

- **Mass-assignment prevention:** Mutation/action input schemas `MUST` explicitly allowlist accepted properties and reject unexpected keys (`strict` mode) — never spread raw parsed `req.body` or allow client-supplied `role`, `tenantId`, `userId`, `status`, or computed totals.
- **Safe coercion discipline:** `z.coerce.number()` `MUST NOT` be used blindly without explicit checks against empty string (`Number('') === 0`), `NaN`, and `Infinity`. Prefer explicit preprocess/string parsing with `.finite()` and tight bounds.
- **Monetary parsing invariant:** Currency inputs `MUST` be parsed from validated decimal strings into integer minor units (or fixed-precision decimal strings) with exact rounding rules — never floating-point multiplication (`parseFloat(s) * 100`).
- **Safe URL & redirect schemas:** URL schemas `MUST` enforce explicit protocol allowlists (`https:`, `http:`, `mailto:`, `tel:` as appropriate) and reject `javascript:`, `data:`, `vbscript:`, and protocol-relative `//evil.com` redirects per [security-frontend.md](../../.ai/frontend/security-frontend.md).
- **ReDoS prevention:** Custom `.regex()` refinements `MUST` be simple, linear-time, and bounded by `.max()` length checks beforehand — never write nested-quantifier backtracking regexes on unbounded user input.
- **Bounded payload & array sizes:** Every array, batch, and string field `MUST` enforce `.max()` caps to prevent memory-exhaustion DoS on client and server parsers.
- **No secret leakage in error payloads:** Validation error formatting `MUST` never echo sensitive submitted values (passwords, tokens, API keys) back into logs, analytics, or client error responses.
- **Env validation separation:** Server secrets `MUST` live in a `server-only` Zod schema separate from `NEXT_PUBLIC_*` client env validation so secrets can never bundle into browser code.

## 5. Performance Rules

- **Module-scope schema definitions:** Declare schemas once at module top level — never construct `z.object(...)` dynamically inside React render bodies, loops, or per-row validators.
- **Prefer `z.discriminatedUnion` over `z.union`:** Discriminated unions resolve in O(1) via tag lookup instead of sequentially attempting every branch.
- **Reuse compiled primitives:** Compose shared primitive schemas (`UuidSchema`, `IsoDateSchema`) rather than duplicating complex refinements across dozens of files.
- **Guard parse frequency:** Validate API payloads once at the network/DAL boundary (not redundantly on every component render); debounce expensive cross-field client checks if needed.
- **Payload size sanity:** For huge read-only tabular responses (thousands of uniform rows), benchmark schema parsing cost; keep row schemas flat and avoid heavy nested `.superRefine()` loops per cell.
- **Tree-shaking & bundle weight:** Keep Zod schemas clean and lean; avoid importing server-only validation libraries into client bundles alongside Zod.

## 6. Testing Rules

| Scenario | Tooling | Mandatory Assertion |
|---|---|---|
| Valid & boundary inputs | Vitest | Exact min/max lengths, empty optional vs omitted, trimmed strings, integer min/max bounds |
| Rejection & adversarial inputs | Vitest | Unknown keys rejected on mutation schemas, `javascript:`/`//evil.com` URLs blocked, oversized arrays/strings fail |
| Coercion & money edge cases | Vitest | `''` does not coerce silently to `0`; `NaN`/`Infinity` rejected; `19.99` -> `1999` exact minor units |
| `searchParams` & storage fallbacks | Vitest | Malformed `?page=abc` or corrupted JSON falls back cleanly without throwing |
| Type alignment | Vitest `expectTypeOf` / `tsc` | `z.input` / `z.output` match form defaults and API DTO contracts |

- Security-critical schemas (redirects, external URLs, file metadata, webhooks, env vars) `MUST` have dedicated adversarial unit test cases.
- Do not mock Zod in unit tests; execute real schemas directly for fast, deterministic confidence.

## 7. Code Review Checklist

- [ ] Schema suffixed with `*Schema`; TypeScript types derived via `z.infer`/`z.input`/`z.output` (zero duplicate interfaces).
- [ ] All trust boundaries (`fetch`, actions, routes, `params`/`searchParams`, `env`, storage, `postMessage`, WS) validated via Zod.
- [ ] Mutation schemas reject unknown keys (strict mode) and exclude privileged fields (`tenantId`, `role`, `price`).
- [ ] Strings trimmed where appropriate with explicit `.min()`/`.max()`; arrays have `.max()` caps.
- [ ] No blind `z.coerce.number()` accepting `''` as `0` or missing `.finite()`.
- [ ] Money schemas avoid IEEE-754 float multiplication.
- [ ] URL/redirect schemas allowlist safe protocols and block `javascript:`, `data:`, and `//evil.com`.
- [ ] Schemas declared at module scope with no nested-quantifier ReDoS regexes.
- [ ] Server secret env schema separated from `NEXT_PUBLIC_*` and guarded with `server-only`.
- [ ] Validation error messages are user-safe and never echo passwords, tokens, or secrets.

## 8. Common Mistakes

| Mistake | Impact | Required Fix |
|---|---|---|
| Using `z.coerce.number()` without empty/finite guards | `''` becomes `0`; `NaN`/huge floats slip in | Reject empty strings explicitly + enforce `.finite()`, `.int()`, bounds |
| Missing `.strict()` on mutation input schemas | Extra/unexpected fields accepted silently | Enforce strict mode on write schemas |
| Missing `.max()` on strings and arrays | Memory exhaustion / DB truncation / ReDoS risk | Align explicit `.max()` caps with DB & payload budgets |
| Duplicating hand-written TS `interface` beside Zod schema | Runtime validator drifts silently from TS type | Infer TS types directly from schema |
| Parsing `searchParams` with throwing `.parse()` | App crashes on tampered `?page=xyz` link | Use `safeParse` or `.catch(defaultValue)` |
| Creating Zod schemas inside React render body | Unnecessary allocations & broken memoization | Hoist schemas to module scope |
| Echoing raw rejected input values in logs/errors | Leaks passwords, tokens, or PII into telemetry | Log field paths & error codes only |
| Mixing server secret env vars into client schema | Build exposure or runtime undefined crash | Split `env.server` (`server-only`) from public env |

## 9. AI Instructions

1. **Check installed Zod version & shared primitives first:** Inspect `package.json`, `src/lib/schemas/`, and adjacent `*.schema.ts` files before authoring new schemas.
2. **Enforce single source of truth:** Always export both `*Schema` and inferred types; never hand-write duplicate DTO interfaces.
3. **Hardening by default:** Always include `.trim()`, explicit `.min()`/`.max()` limits, strict unknown-key rejection on mutation inputs, protocol allowlists on URLs, and safe finite/minor-unit parsing for numbers and money.
4. **Separate input vs output cleanly:** Whenever `.transform()` or `.default()` is present, export both `Input` and `Output` types so React Hook Form defaults align cleanly.
5. **Never leak secrets or internal rules:** Keep server-only async invariants in `server/` and redact sensitive values from validation error logs/messages.
6. **Add targeted boundary tests:** Test min/max boundaries, unknown keys, malformed query/storage fallbacks, and adversarial URL/coercion inputs.

## 10. Production Checklist

- [ ] `src/env.ts` fails fast at startup on missing/invalid config with clear non-secret diagnostic messages.
- [ ] Every external ingress point (HTTP, actions, routes, `searchParams`, storage, `postMessage`, WS) parses through Zod before domain access.
- [ ] All mutation schemas verified strict (unknown keys rejected) and free of client-supplied identity/pricing fields.
- [ ] All string, array, and numeric schemas declare explicit bounded limits matching DB/API constraints.
- [ ] URL, redirect, and money schemas verified against adversarial and float-rounding test suites.
- [ ] Zero dynamic schema allocation inside render paths or hot loops.
- [ ] Validation logs redact submitted secret/PII values; responses return structured user-safe field errors.
- [ ] Client/server schema imports verified clean of `server-only` leaks during production build.
