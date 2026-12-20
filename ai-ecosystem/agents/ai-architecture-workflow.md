# AI Architecture Workflow (C4 / RFC / ADR + Adversarial Critique)

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and aligns with [../../architecture/README.md](../../architecture/README.md).  
> **Scope:** Repeatable AI-assisted drafting and adversarial cross-model critique of C4 diagrams, RFCs, TDDs, and ADRs prior to irreversible implementation.  
> **Companion Specs:** [./task-decomposition-workflows.md](./task-decomposition-workflows.md) · [./ai-review-workflow.md](./ai-review-workflow.md) · [./long-term-memory-strategy.md](./long-term-memory-strategy.md)

---

## 1. When This Workflow Is Mandatory

Execute before writing production code whenever a change touches an irreversible or high-blast-radius boundary listed in [../../architecture/README.md](../../architecture/README.md):
- Service extraction or new deployable container.
- Multi-tenancy model, auth/SSO protocol, or cross-tenant trust boundary.
- Financial/ledger/inventory schema semantics or public API versioning.
- Waiver of a `MUST` standard ([../../.ai/standards/base-contract.md](../../.ai/standards/base-contract.md)).

---

## 2. Draft → Adversarial Critique → Decision Loop

```mermaid
flowchart LR
    G["1. Grounding (ADRs + Constraints)"] --> D["2. Draft C4 / RFC / ADR"]
    D --> C["3. Independent Adversarial Critique (Different Model)"]
    C --> R{"Unresolved BLOCKER/HIGH?"}
    R -- "Yes" --> Rev["4. Revise Alternatives & Controls"]
    Rev --> C
    R -- "No" --> H["5. Human Owner Sign-Off (Accepted)"]
    H --> Slice["6. Decompose Vertical Slices"]
```

### Phase 1 — Grounding Packet
Load strictly relevant context per [./context-loading-strategy.md](./context-loading-strategy.md):
- Active baseline ADRs ([../../architecture/adr/README.md](../../architecture/adr/README.md) & [../../.ai/memory/architecture-decisions.md](../../.ai/memory/architecture-decisions.md)).
- Matching blueprint from [../../architecture/README.md](../../architecture/README.md) (`modular-monolith.md`, `multi-tenant-saas.md`, `billing-ledger-architecture.md`, `crm-architecture.md`, `erp-architecture.md`, `offline-first-mobile.md`, `three-d-web-architecture.md`).
- Measured constraints (SLA/SLO, traffic, data residency, compliance, team size) — **never invent fake numbers**; mark unknowns as `TBD / ASSUMPTION`.

### Phase 2 — Structured Artifact Drafting
Select canonical templates (zero invented formats):
- **C4 Diagrams:** [../../architecture/c4-context-template.md](../../architecture/c4-context-template.md) · [../../architecture/c4-container-template.md](../../architecture/c4-container-template.md) · [../../architecture/c4-component-template.md](../../architecture/c4-component-template.md)
- **RFC / Technical Design:** [../../docs/templates/rfc.md](../../docs/templates/rfc.md) · [../../docs/templates/tdd.md](../../docs/templates/tdd.md)
- **ADR:** [../../architecture/adr/0000-template.md](../../architecture/adr/0000-template.md) (must record at least 2 real alternatives, rejected reasons, consequences, and rollback/exit path).

### Phase 3 — Adversarial Critique (Independent Model Family)
Invoke a **separate agent / distinct model family** tasked explicitly to **break the design** using [../../.ai/reviews/architecture-review.md](../../.ai/reviews/architecture-review.md) and [../../.ai/reviews/security-review.md](../../.ai/reviews/security-review.md):
- Attack vectors: cross-tenant leaks, privilege escalation, SSRF, replay, webhook spoofing, secret exposure.
- Consistency & failure modes: dual-writes without transactional outbox, partial failures, clock skew, hot partitions, retry storms, missing timeouts/circuit breakers.
- Cost & complexity: premature microservices vs modular monolith default.
- Zero-downtime migration & rollback: Expand-Contract phases, irreversible drops, mixed-version compatibility.

### Phase 4 — Revise & Escalate
- Author updates draft to resolve every `BLOCKER`/`HIGH` critique (or explicitly documents accepted residual risk).
- Cap critique↔revise loop at **2 iterations** before human architecture-board review.

### Phase 5 — Human Acceptance & Decomposition
- AI agents MUST leave new ADRs in `Proposed` status — **only human owners** flip status to `Accepted`.
- Update summary row in [../../.ai/memory/architecture-decisions.md](../../.ai/memory/architecture-decisions.md) upon acceptance.
- Hand off accepted design to [./task-decomposition-workflows.md](./task-decomposition-workflows.md).

---

## 3. Anti-Patterns to Reject

- Presenting a single option with a fabricated straw-man alternative.
- Copying an outdated blueprint verbatim without adapting failure modes to current repo constraints.
- Marking an ADR `Accepted` autonomously without human owner sign-off.
- Skipping rollback/exit strategy or operational observability requirements.

---

## 4. Verification Gate

- Draft uses canonical C4 / RFC / ADR template and links cleanly to affected baseline ADRs.
- Independent adversarial critique completed against [../../.ai/reviews/architecture-review.md](../../.ai/reviews/architecture-review.md).
- Unknown metrics are flagged explicitly as assumptions; ADR remains `Proposed` until human approval.

---

## 5. Cross-References

- Architecture hub: [../../architecture/README.md](../../architecture/README.md)
- ADR index & governance: [../../architecture/adr/README.md](../../architecture/adr/README.md)
- Architecture review rubric: [../../.ai/reviews/architecture-review.md](../../.ai/reviews/architecture-review.md)
- RFC / TDD templates: [../../docs/templates/rfc.md](../../docs/templates/rfc.md) · [../../docs/templates/tdd.md](../../docs/templates/tdd.md)
- Architecture prompt: [../../.ai/prompts/architecture-review.md](../../.ai/prompts/architecture-review.md)
