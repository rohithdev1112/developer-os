# Rule: Universal Coding Standards

> **Scope:** All languages, runtimes, scripts, and infrastructure-as-code in `developer-os` and bootstrapped projects.  
> **Companion files:** [clean-code.md](./clean-code.md), [error-handling.md](./error-handling.md), [naming.md](./naming.md), [security.md](./security.md).

---

## 1. Non-Negotiable Constraints

### DO (`MUST`)
- **Explicit inputs & outputs:** Validate every external boundary (HTTP, CLI args, env vars, queue payloads, webhooks, file reads, third-party API responses) into typed domain values before processing.
- **Deterministic state:** Prefer pure functions and immutable data transformations in domain/business logic. Isolate I/O, clocks, UUIDs, and randomness behind injected ports.
- **Fail fast and closed:** Reject invalid configuration at process startup (`process.exit(1)` after structured error log). Deny access by default when auth/permission state is missing or ambiguous.
- **Bounded work:** Cap loops, retries, batch sizes, pagination limits, payload sizes, regex backtracking, and concurrency pools.
- **Idempotency at boundaries:** State-changing webhooks, payment calls, invoice posts, and retryable jobs must accept and enforce an idempotency key.
- **Explicit timezones & units:** Store timestamps in UTC ISO-8601 / `TIMESTAMPTZ`. Encode units in variable names (`timeoutMs`, `sizeBytes`, `amountCents`).
- **Exact numeric math for money:** Represent currency in integer minor units or fixed-precision decimal types (`DECIMAL`/`NUMERIC`, `decimal.js`, `brick/math`).

### DON'T (`MUST NOT`)
- Never commit stubs, `TODO` placeholders in critical security/billing paths, dead commented-out code, or debug `console.log` / `var_dump` statements.
- Never swallow exceptions or return fake success payloads on failure.
- Never perform implicit type coercion on untrusted inputs (`==`, `!=`, loose truthiness for numbers/IDs where `0` or `""` is valid).
- Never mutate function parameter objects/arrays unless mutation is explicitly part of the function contract and name.
- Never hard-code URLs, credentials, tenant IDs, feature flags, or environment-specific paths.
- Never add a new dependency when standard library APIs or existing workspace packages solve the problem safely.

---

## 2. Boundary & Dependency Rules

| Layer | May Depend On | Must NOT Depend On |
|---|---|---|
| `domain/` (entities, value objects, domain errors) | Standard library, pure math/date utilities | HTTP frameworks, ORMs, DB drivers, React/UI, `process.env` |
| `application/` (use cases, ports, DTOs) | `domain/`, port interfaces | Concrete HTTP/Express/Next/Laravel/DB implementations |
| `infrastructure/` (repositories, gateways, mailers) | `domain/`, `application/` ports, SDKs/drivers | UI components, HTTP request/response objects |
| `presentation/` (controllers, routes, Server Actions, UI) | `application/` use cases, schema validators | Raw DB queries, ORM models leaking directly as API responses |

---

## 3. Control Flow & Function Discipline

- **Guard clauses over nesting:** Keep nesting depth `<= 3`. Return/throw early for invalid preconditions.
- **Single responsibility:** Split functions when they mix parsing + business rules + persistence + formatting.
- **Resource cleanup:** Use `try/finally`, `using` (Explicit Resource Management), `AbortController`, or `finally { client.release(); }` for locks, DB clients, streams, timers, and WebGL resources.
- **Timeouts on all outbound I/O:** Every HTTP request, DB query, Redis call, and child process must define an explicit timeout and cancellation signal.
- **No magic values:** Extract status codes, TTLs, retry counts, role names, and tax/ledger rules into named constants or typed enums/unions.

```ts
// GOOD: bounded, typed, explicit timeout, safe resource lifecycle
export async function fetchWithTimeout(
  url: string,
  init: RequestInit,
  timeoutMs: number,
): Promise<Response> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    return await fetch(url, { ...init, signal: controller.signal });
  } finally {
    clearTimeout(timer);
  }
}
```

---

## 4. Diff & Change Hygiene

- Keep changes minimal and scoped to the requested task; never mix opportunistic refactors or formatting churn with bug fixes.
- Match existing repository conventions unless they violate a security or correctness gate in [security.md](./security.md).
- Delete obsolete code and tests rather than commenting them out.
- Never alter lockfiles unless a dependency change is intentionally part of the task.

---

## 5. Verification Gates

Before declaring any code change complete:
1. Run formatter check (`prettier` / `biome` / Pint).
2. Run static analysis & linter (`eslint`, `tsc --noEmit`, `phpstan`).
3. Run targeted unit/integration tests covering happy path, boundary cases, and failure/auth paths.
4. Run secret scan (`gitleaks`) on staged diffs or CI.
5. Inspect `git diff` for stray logs, unused imports, overly broad catch blocks, and unrequested edits.
