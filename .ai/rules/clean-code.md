# Rule: Clean Code & Maintainability

> **Scope:** All source code across backend, frontend, mobile, PHP, and 3D modules.  
> **Principle:** Code is read 10x more than it is written. Optimize for clarity, locality of reasoning, and safe changeability.

---

## 1. Cohesion & Complexity Budgets

| Metric | Target | Hard Ceiling (Require Refactor or Justification) |
|---|---|---|
| Function length | 10–40 lines | `> 60` lines |
| Cyclomatic complexity | `<= 8` | `> 12` |
| Nesting depth | `<= 2` | `> 3` |
| Positional parameters | `<= 3` | `> 4` (convert to typed options object) |
| File length (module) | `<= 250` lines | `> 400` lines (excluding generated/schema files) |

---

## 2. Structural Rules

### DO (`MUST`)
- **Early returns:** Handle invalid/edge states at the top of the function to keep the happy path unindented.
- **One level of abstraction per function:** Orchestrators call named steps; leaf helpers implement mechanics.
- **Colocate by feature/domain:** Keep route schema, service, repository, and tests near the owning domain module rather than scattering files across giant global folders.
- **Explain *why*, not *what*:** Comments capture invariants, regulatory rules, performance tradeoffs, or upstream bug references — never narrate syntax.
- **Parse, don't validate:** Convert raw strings/objects into valid domain types once at the boundary so inner code cannot receive illegal states.
- **Make illegal states unrepresentable:** Model mutually exclusive workflows with discriminated unions instead of 5 independent booleans (`isLoading`, `isError`, `isSuccess`, `isEmpty`, `isStale`).

### DON'T (`MUST NOT`)
- **No premature abstraction (Rule of Three):** Do not invent generic base classes or plugin registries for one call site. Prefer duplication over the wrong abstraction.
- **No boolean flag parameters** that silently flip function behavior (`saveUser(data, true, false)`). Use explicit names or options objects.
- **No speculative extensibility:** Build what the requirement and immediate contract need, not hypothetical "future phases."
- **No hidden side effects:** A function named `getInvoiceTotal` must never write to the DB, increment counters, or mutate the invoice.
- **No shotgun globals / ambient singletons** in domain logic; pass dependencies explicitly so code is testable and concurrency-safe.

---

## 3. Refactoring Example: Illegal States vs. Discriminated Union

```ts
// BAD: 16 possible combinations, most invalid
interface FetchState<T> {
  loading: boolean;
  data: T | null;
  error: Error | null;
}

// GOOD: exactly 4 valid states
export type AsyncState<T, E = string> =
  | { readonly status: "idle" }
  | { readonly status: "loading" }
  | { readonly status: "success"; readonly data: T }
  | { readonly status: "error"; readonly error: E };
```

---

## 4. Dead Code & Technical Debt Policy

- Delete unused exports, variables, feature flags, and fallback paths immediately; Git preserves history.
- Track deliberate compromises with `// TODO(TICKET-123): <reason & removal condition>`. Anonymous `// TODO: fix later` comments are rejected in review.
- Never suppress linter rules globally at file top when a single-line suppression with rationale is needed.

---

## 5. Review Checklist
- Can a senior engineer unfamiliar with the PR understand the module flow in < 2 minutes?
- Does every branch have a clear domain reason and test?
- Are side effects (DB writes, events, emails, network calls) visually obvious at the call site?
