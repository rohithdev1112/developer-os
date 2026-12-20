# Feature Request & Requirements Template

> **Instructions:** Complete before delegating non-trivial implementation. Ambiguous business rules (billing, tax, permissions, retention) must be resolved explicitly — never guessed silently by an AI agent.  
> **Follow-up workflow:** [../workflows/new-feature.md](../workflows/new-feature.md).

---

## Metadata
- **Title:** `<Feature Name>`
- **Domain / Module:** `<CRM | ERP | Billing | Auth | Platform | UI | Mobile | 3D>`
- **Owner / Requester:** `<name / team>`
- **Priority / Target Release:** `<P0 | P1 | P2>` / `<milestone>`
- **Tech Spec Required:** `YES` (multi-file / new API / schema / auth / billing) | `NO`

---

## 1. Problem Statement & Outcome
- **Who** is blocked or underserved today?
- **What** concrete problem occurs (quantify impact where known)?
- **Success Metric:** How will we verify this solved the problem after launch?

## 2. Scope
- **In Scope:**
  - `<concrete capability 1>`
  - `<concrete capability 2>`
- **Explicit Non-Goals (Out of Scope):**
  - `<item intentionally excluded from this release>`

## 3. Acceptance Criteria (Testable)
- [ ] Given `<precondition / role / tenant>`, when `<action>`, then `<expected outcome + status/UI state>`.
- [ ] Given `<invalid or boundary input>`, when `<action>`, then `<validation/error response + preserved state>`.
- [ ] Given `<unauthorized role or Tenant B ID>`, when `<action>`, then `<403/404 denial, zero data leak>`.
- [ ] Given `<empty dataset / network failure / slow API>`, when `<viewed>`, then `<empty/error/loading state rendered>`.

## 4. Domain, Security & Compliance Impact
- **Authentication / Roles (RBAC/ABAC):** `<who may read, create, edit, delete, export>`
- **Multi-Tenancy:** `<tenant-scoped? cross-tenant sharing allowed? RLS impact?>`
- **Data Sensitivity & Retention:** `<PII / PCI / financial ledger? audit log required? GDPR export/delete?>`
- **External Integrations / Webhooks:** `<provider, timeout, idempotency, failure fallback>`
- **Backwards Compatibility / Breaking Change:** `NO` | `YES (specify version/migration plan)`

## 5. UX & Non-Functional Requirements *(If Applicable)*
- **Responsive / Platforms:** `<desktop, mobile web, iOS, Android>`
- **Accessibility / Motion:** `<WCAG 2.2 AA, keyboard flows, reduced-motion>`
- **Performance / Scale:** `<expected RPS, dataset size, p95 latency target>`
- **Feature Flag / Rollout:** `<flag name, canary audience, kill switch>`

## 6. Open Questions (Must Resolve Before Build)
- [ ] `<question 1 — owner>`
- [ ] `<question 2 — owner>`
