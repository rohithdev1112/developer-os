# Base Engineering Standard Contract

> **Authority:** Shared base contract governing every engineering standard under `.ai/standards/` and cross-referenced domain specs.  
> **Precedence:** Inherits from [AGENTS.md](../../AGENTS.md). Security invariants in `.ai/security/` always override convenience rules.

---

## 1. Normative Language (RFC 2119)

| Keyword | Meaning | Failure Severity |
|---|---|---|
| `MUST` / `MUST NOT` | Non-negotiable invariant; CI or PR reviewer blocks merge on violation | `BLOCKER` / `HIGH` |
| `SHOULD` / `SHOULD NOT` | Strong default; deviations require brief written rationale in the PR | `MEDIUM` |
| `MAY` | Optional practice left to module owner judgment | `LOW` / `NIT` |

---

## 2. Universal Non-Negotiables Across Every Standard

1. **Zero duplicated standards:** Every topic has exactly one canonical document indexed in [README.md](./README.md). Other documents cross-link instead of copying rules.
2. **Enforceable over aspirational:** Every `MUST` rule maps to an automated gate (linter, typecheck, static analyzer, test, SQL constraint, CI check) or an explicit PR review item.
3. **Fail closed & secure by default:** Inputs are untrusted, permissions default to deny, queries are parameterized, and tenant boundaries are enforced server-side.
4. **Explicit failure handling:** Never swallow exceptions, never silently coerce invalid data, never return `200 OK` on errors.
5. **Reversibility & auditability:** Schema, API, infra, and release changes must account for backward compatibility, observability, and rollback.

---

## 3. Standard Document Anatomy

New or updated standard files under `.ai/standards/` SHOULD follow this minimal structure:
1. **Header & Scope:** Authority link to this contract + applicable stacks/layers.
2. **Normative Rules:** Numbered `MUST` / `MUST NOT` / `SHOULD` rules.
3. **Decision Matrix / Canonical Contract:** Concise table or spec (no tutorial prose, no demo code).
4. **Verification Gate:** Automated tool + manual PR review trigger.
5. **Cross-References:** Direct links to canonical sibling standards.

---

## 4. Exception & Waiver Process

1. A `MUST` rule MAY be waived only via an ADR under `architecture/adr/` recording: rule ID, business/technical justification, blast radius, compensating control, owner, and **expiry date** (max 90 days for security waivers).
2. Silent inline suppressions (`@ts-ignore`, `eslint-disable`, `phpstan-ignore`) without a linked ticket and rationale violate this contract.
3. Security waivers require security-owner sign-off; financial/ledger waivers require architecture-owner sign-off.
