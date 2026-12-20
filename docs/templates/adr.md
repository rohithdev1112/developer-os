# ADR-[NNNN]: [Imperative Decision Title]

> Copy into `architecture/adr/NNNN-short-title.md`. Canonical repo version: [`../../architecture/adr/0000-template.md`](../../architecture/adr/0000-template.md).

- **Status:** `[Proposed | Accepted | Deprecated | Superseded by ADR-XXXX]`
- **Date:** `[YYYY-MM-DD]`
- **Decision Makers:** `[Names / Roles]`
- **Reviewers (Security / Domain):** `[Names / Roles]`
- **Related Links:** `[RFC / TDD / Issue / PR]`

---

## 1. Context

Describe the concrete problem, constraints (scale, latency, compliance, cost, team structure), and why a decision is needed now.

## 2. Decision Drivers

- `[Driver 1]`
- `[Driver 2]`
- `[Driver 3]`

## 3. Options Considered

### Option A: `[Name]`
- **Summary:** `[1–2 sentences]`
- **Pros:** `[...]`
- **Cons / Risks:** `[...]`

### Option B: `[Name]`
- **Summary:** `[1–2 sentences]`
- **Pros:** `[...]`
- **Cons / Risks:** `[...]`

### Option C: `[Status Quo / Do Nothing]`
- **Summary:** `[1–2 sentences]`
- **Pros:** `[...]`
- **Cons / Risks:** `[...]`

## 4. Decision

We will adopt **`[Option X]`** because `[decisive rationale tied to drivers]`.

### Binding Rules / Invariants
1. `[Concrete enforceable rule]`
2. `[Concrete enforceable rule]`

## 5. Consequences

- **Positive:** `[Benefits gained]`
- **Negative / Trade-Offs:** `[Costs accepted + mitigations]`
- **Security / Compliance Impact:** `[Auth, tenant isolation, PII, audit impact]`
- **Reversibility:** `[High | Medium | Low — explain exit path]`

## 6. Enforcement & Follow-Up

- **Automated Gate:** `[CI lint, DB constraint, integration test]`
- **Review Trigger:** `[Metric or event that prompts revisiting this decision]`
