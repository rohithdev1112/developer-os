# ADR-NNNN: [Short Imperative Decision Title]

- **Status:** `[Proposed | Accepted | Deprecated | Superseded by ADR-XXXX]`
- **Date:** `[YYYY-MM-DD]`
- **Decision Makers:** `[Roles / Names]`
- **Domain / Scope:** `[e.g., Platform | Multi-Tenancy | Billing | Security | Mobile]`
- **Related Links:** `[RFC / TDD / Issue / Supersedes ADR-XXXX]`

---

## 1. Context & Problem Statement

Describe the technical, business, security, or compliance forces driving this decision. Include concrete constraints (latency targets, team size, regulatory rules, existing dependencies, cost envelope).

## 2. Decision Drivers

- `[Driver 1: e.g., Zero cross-tenant leakage under shared PostgreSQL clusters]`
- `[Driver 2: e.g., Sub-200ms p95 API latency without distributed 2PC overhead]`
- `[Driver 3: e.g., Auditability required for SOC 2 Type II / financial controls]`

## 3. Considered Options

1. **Option A — `[Name]`:** Brief summary.
2. **Option B — `[Name]`:** Brief summary.
3. **Option C — `[Name]`:** Brief summary (include "do nothing / keep status quo" when relevant).

## 4. Decision Outcome

Chosen option: **`[Option X — Name]`**.

State the concrete rules, invariants, and boundaries that now apply. Be unambiguous enough that code reviewers and AI agents can enforce it in PR review.

### Rationale

| Criterion | Option A | Option B | Option C |
|---|---|---|---|
| Security & Compliance | `[+/-]` | `[+/-]` | `[+/-]` |
| Operational Complexity | `[+/-]` | `[+/-]` | `[+/-]` |
| Cost & Performance | `[+/-]` | `[+/-]` | `[+/-]` |
| Reversibility | `[High/Med/Low]` | `[High/Med/Low]` | `[High/Med/Low]` |

## 5. Consequences

### Positive
- `[Expected benefit 1]`
- `[Expected benefit 2]`

### Negative / Trade-Offs (Accepted Debt)
- `[Trade-off 1 + mitigation]`
- `[Trade-off 2 + mitigation]`

### Security, Compliance & Operational Impact
- **Attack surface change:** `[None | Describe new boundary & control]`
- **Data migration / rollback:** `[Reversible? Expand-contract needed?]`
- **Observability required:** `[New metrics, logs, alerts]`

## 6. Verification & Enforcement

How will we prove compliance continuously?
- Automated gate: `[CI check, lint rule, DB constraint, Testcontainers test]`
- Review checklist: `[Link to checklist item]`
- Review trigger / revisit date: `[Condition that would justify revisiting this ADR]`
