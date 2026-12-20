# PRD: [Feature / Initiative Name]

- **Product Owner:** `[Name]`
- **Engineering Lead:** `[Name]`
- **Design Lead:** `[Name]`
- **Status:** `[Discovery | Ready for Design | Approved | In Delivery | Shipped]`
- **Target Release:** `[Quarter / Date]`
- **Related Links:** `[Figma | RFC | TDD | Jira/Linear Epic]`

---

## 1. Problem Statement & Evidence

State the user/business problem clearly, backed by data (support tickets, funnel drop-off, churn reasons, customer interviews, operational cost).

## 2. Target Users & Personas

| Persona | Primary Need | Frequency | Key Constraint |
|---|---|---|---|
| `[e.g., Finance Manager]` | `[Automated invoice reconciliation]` | `[Daily]` | `[Zero discrepancy tolerance]` |

## 3. Success Metrics & Guardrails

| Metric Type | Metric | Baseline | Target | Measurement Window |
|---|---|---|---|---|
| Primary KPI | `[e.g., Invoice settlement time]` | `[48h]` | `[<= 4h]` | `[30 days post-GA]` |
| Guardrail | `[e.g., Support tickets / billing error rate]` | `[0.2%]` | `[<= 0.2%]` | `[Continuous]` |
| Performance | `[e.g., p95 page/API latency]` | `[350ms]` | `[<= 200ms]` | `[Continuous]` |

## 4. Scope & Requirements

### Functional Requirements (Prioritized)
- **Must Have (P0):** `[Requirement + concrete user outcome]`
- **Should Have (P1):** `[...]`
- **Could Have (P2):** `[...]`

### Non-Functional & Compliance Requirements
- **Roles & Permissions:** `[Who can view/create/edit/approve/export/delete?]`
- **Multi-Tenancy & Audit:** `[Audit events required? Tenant-level config?]`
- **Accessibility & Devices:** `[WCAG 2.2 AA, desktop/mobile viewport targets]`
- **Localization / Currency / Tax:** `[Locales, ISO currencies, GST/VAT rules]`
- **Data Retention / Privacy:** `[Exportability, GDPR erasure impact]`

### Out of Scope (Non-Goals)
- `[Explicitly excluded item 1]`
- `[Explicitly excluded item 2]`

## 5. User Flows & UI States

Cover happy path **plus**:
- Loading state
- Empty state (first-time user vs filtered zero results)
- Validation & server error recovery
- Offline / permission-denied / concurrent-edit states

## 6. Acceptance Criteria

- [ ] **Given** `[context]`, **When** `[action]`, **Then** `[observable outcome]`.
- [ ] **Given** `[unauthorized user / other tenant]`, **When** `[attempts action]`, **Then** `[denied with zero side effect]`.
- [ ] **Given** `[duplicate submission / network retry]`, **When** `[re-sent]`, **Then** `[single idempotent outcome]`.

## 7. Dependencies, Risks & Rollout

- **Upstream/Downstream Dependencies:** `[Teams, PSP, legal/tax sign-off]`
- **Key Risks & Mitigations:** `[Risk -> Mitigation]`
- **Launch Plan:** `[Internal dogfood -> Beta tenants -> GA + feature flag]`
- **Docs / Support Readiness:** `[Help center update, macro, release notes]`
