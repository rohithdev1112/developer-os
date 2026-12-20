# Architecture Decision Records (ADRs)

Immutable log of architecturally significant decisions across the Enterprise Developer OS. An ADR captures **context, decision, alternatives rejected, and consequences** so future engineers and AI agents understand *why* a rule exists before proposing changes.

---

## When an ADR Is Mandatory

Write a new ADR before merging any PR that:
- Alters default architecture style (e.g., extracting a microservice, introducing CQRS/event sourcing).
- Selects a database, tenancy model, auth protocol, message broker, or payment/tax provider.
- Defines financial/ledger semantics, rounding rules, or fiscal compliance invariants.
- Weakens, exempts, or supersedes an existing security or correctness gate.
- Changes public API versioning or deprecation policy.

---

## Lifecycle & Immutability

```mermaid
stateDiagram-v2
    [*] --> Proposed
    Proposed --> Accepted: Owner + Security/Arch Review
    Proposed --> Rejected: Alternatives Chosen
    Accepted --> Deprecated: Capability Retired
    Accepted --> Superseded: Replaced by Newer ADR
```

1. **Never rewrite an accepted ADR's decision.** If direction changes, add a new ADR (e.g., `0004-...`), mark the old one `Superseded by ADR-0004`, and link both ways.
2. **Filename format:** `NNNN-kebab-case-title.md` (zero-padded 4 digits, sequential).
3. **Keep it concise:** 1–2 pages. Deep technical specs belong in an [RFC](../../docs/templates/rfc.md) or [TDD](../../docs/templates/tdd.md) linked from the ADR.

---

## ADR Index

| ID | Title | Status | Scope |
|---|---|---|---|
| [0000](./0000-template.md) | ADR Template | Template | All projects |
| [0001](./0001-universal-agents-contract.md) | Universal `AGENTS.md` Single-Source AI Contract | Accepted | Repository & AI tooling |
| [0002](./0002-security-by-default-baseline.md) | Security-by-Default Baseline (OWASP Top 10 / API Top 10 / ASVS L2) | Accepted | All derived systems |
| [0003](./0003-decimal-money-and-double-entry.md) | Integer Minor-Unit / Fixed-Precision Money & Double-Entry Ledger | Accepted | Billing, ERP, FinTech |
