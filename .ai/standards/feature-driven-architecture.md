# Feature-Driven Architecture (FDA) Standards

> **Base Contract:** [base-contract.md](./base-contract.md).  
> **Scope:** Frontend apps (React, Next.js, React Native), Node/Express modular monoliths, and PHP/Laravel modular applications.

---

## 1. Core Model

Organize code by **business capability / vertical slice**, not globally by technical file type (`controllers/`, `services/`, `hooks/`, `components/`).

```text
app / src/
├── shared/          # Pure, domain-agnostic primitives (UI kit, http client, clock, logger, money)
├── entities/        # Optional shared read-only domain value types/schemas (strictly minimal)
└── features/
    └── <feature>/   # Cohesive vertical slice (e.g., invoices, deals, stock-transfers)
        ├── index.ts # Public API surface ONLY (explicit named exports)
        ├── domain/  # Entities, value objects, invariants, state machines, errors
        ├── application/ # Use cases / services, DTO schemas, port interfaces
        ├── infrastructure/ # Repositories, external adapters, mappers
        ├── presentation/   # Routes/controllers/components/hooks (thin transport/UI)
        └── __tests__/      # Slice unit, integration, and authorization tests
```

---

## 2. Normative Boundary Rules

1. **`[FDA-1]` Single Public Entrypoint:** External callers `MUST` import from `@/features/<name>` (`index.ts` / explicit PHP public contract), `MUST NOT` deep-import internal files (`@/features/billing/infrastructure/...`).
2. **`[FDA-2]` Dependency Direction:** Inside a feature, dependencies `MUST` point inward (`presentation -> application -> domain <- infrastructure`), obeying [../architecture/clean-architecture.md](../architecture/clean-architecture.md).
3. **`[FDA-3]` Zero Lateral Spaghetti:** Feature A `MUST NOT` import Feature B's repository, ORM model, or internal state store. Cross-feature coordination happens via:
   - explicit public application service interface, OR
   - versioned domain event via Transactional Outbox (preferred for ERP/CRM/Billing decoupling).
4. **`[FDA-4]` Shared Kernel Restraint:** `shared/` `MUST NOT` import from `features/`. Promote code to `shared/` only when domain-agnostic and reused by ≥ 3 features.
5. **`[FDA-5]` No Barrel Wildcards:** Public `index.ts` `MUST` use explicit named exports (`export { createInvoice } from ...`), never `export *`, to preserve tree-shaking and prevent circular dependencies.
6. **`[FDA-6]` Database Ownership:** Tables owned by a feature `MUST` be mutated only through that feature's service/repository layer. Other features read via explicit public queries, views, or projected read models.

---

## 3. Enforcement & Verification Gate

- **JS/TS:** ESLint `no-restricted-imports` / `eslint-plugin-boundaries` / dependency-cruiser blocking deep imports and `shared -> features` edges.
- **PHP:** Deptrac layer rules enforcing namespace boundaries across `Modules\<Feature>\*`.
- **PR Review:** Any new cross-feature dependency must justify why an event or public contract was not used.

## Cross-References
- [./folder-structure.md](./folder-structure.md) · [../architecture/clean-architecture.md](../architecture/clean-architecture.md) · [../../architecture/modular-monolith.md](../../architecture/modular-monolith.md) · [../frontend/folder-structure.md](../frontend/folder-structure.md) · [../react-native/folder-structure.md](../react-native/folder-structure.md)
