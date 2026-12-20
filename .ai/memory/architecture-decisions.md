# Memory: Architecture Decision Log (ADR Summary)

> **Purpose:** Compact durable record of active baseline ADRs adopted across `developer-os`.  
> **Rule:** Never silently reverse an `Accepted` decision below. Changing a baseline decision requires a new ADR proposal with tradeoffs, security impact, and migration plan.

---

## Active Baseline Decisions

| ADR | Status | Decision | Rationale |
|---|---|---|---|
| `ADR-001` | Accepted | **TypeScript strictness everywhere** (`strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `verbatimModuleSyntax`) | Eliminates whole classes of null/undefined, implicit `any`, and ESM bundling defects at compile time. |
| `ADR-002` | Accepted | **Clean / Modular Feature Architecture** (`domain` → `application` → `infrastructure` → `presentation`) | Keeps business rules testable, decoupled from frameworks/ORMs, and safe to evolve. |
| `ADR-003` | Accepted | **PostgreSQL as default relational datastore** for SaaS, CRM, ERP, and Billing | Strong ACID semantics, Row-Level Security (RLS), `NUMERIC`, JSONB, partial indexes, advisory locks, mature migrations. |
| `ADR-004` | Accepted | **Minor-unit integers or `NUMERIC(19,4)` + append-only double-entry ledger** for financial state | Eliminates IEEE-754 rounding errors and ensures auditability/reconcilability for invoicing and payments. |
| `ADR-005` | Accepted | **RFC 9457 Problem Details** for all HTTP API error payloads | Uniform machine-readable error contracts (`type`, `title`, `status`, `detail`, `code`, `traceId`) across Node, Next.js, and PHP APIs. |
| `ADR-006` | Accepted | **Zero client-side secret/token persistence in web `localStorage` or mobile `AsyncStorage`** | Mitigates XSS token exfiltration on web (`HttpOnly` cookies) and plaintext extraction on mobile (Keychain/Keystore). |
| `ADR-007` | Accepted | **Transactional Outbox** for domain events & webhooks paired with DB writes | Guarantees at-least-once delivery without dual-write drift or holding DB locks during external HTTP calls. |
| `ADR-008` | Accepted | **Expand-Contract zero-downtime migrations** with DB-level constraints | Prevents production outages during rolling deploys and enforces integrity even under concurrent writes. |
| `ADR-009` | Accepted | **Defense-in-depth multi-tenancy** (app-layer tenant context + composite indexes + PG RLS) | Ensures a single missed `WHERE` clause cannot leak another tenant's data. |
| `ADR-010` | Accepted | **UUIDv7 (time-ordered) or opaque prefixed IDs** for external API identifiers | Preserves B-tree index locality while avoiding sequential business-volume enumeration leakage. |
| `ADR-011` | Accepted | **Conventional Commits + automated hooks (`lefthook`, `commitlint`, `gitleaks`)** | Enables predictable changelogs, automated semver releases, and pre-commit secret blocking. |
| `ADR-012` | Accepted | **Single canonical AI contract (`AGENTS.md`)** with thin tool adapters (`CLAUDE.md`, `GEMINI.md`, `COPILOT.md`) | Prevents drift between AI coding assistants working on the same repository. |

---

## Recording a Project-Specific ADR

When bootstrapping a project from `developer-os`, append project-specific decisions using:
- **Context:** Problem, constraints, regulatory/compliance drivers.
- **Decision:** Concrete choice made (libraries, protocols, schema pattern).
- **Consequences:** Accepted tradeoffs, operational costs, security controls, and exit strategy.
- **Supersedes / Status:** `Proposed` | `Accepted` | `Deprecated` | `Superseded by ADR-XXX`.
