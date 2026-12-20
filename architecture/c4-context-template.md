# C4 Level 1 — System Context Template

> Copy this file into `docs/architecture/c4-context.md` (or `architecture/c4-context.md`) for each new product or platform. Replace bracketed placeholders. Keep diagrams free of framework names and deployment topology.

- **System Name:** `[System Name]`
- **Owner / Team:** `[Team / Domain Owner]`
- **Classification:** `[Internal | Customer-Facing SaaS | Regulated Financial / PII]`
- **Last Reviewed:** `[YYYY-MM-DD]`
- **Related ADR / RFC:** `[Link]`

---

## 1. Purpose & Business Outcome

State in 2–4 sentences what business problem this system solves, who depends on it, and which core invariant must never be violated (for example: zero cross-tenant leakage, balanced financial ledger, or `< 200 ms` p95 API latency).

## 2. Scope Boundary

- **In Scope:** `[Capabilities owned by this system]`
- **Out of Scope:** `[Capabilities delegated to external SaaS, legacy ERP, or sister systems]`
- **Trust Boundary:** `[Public internet vs corporate VPN vs partner mTLS]`

---

## 3. System Context Diagram

```mermaid
flowchart LR
    customer["Customer User (External Actor)"]
    staff["Operations / Admin User (Internal Actor)"]
    mobileUser["Field Mobile User (iOS / Android)"]

    system["[System Name] (Software System)"]

    idp["Identity Provider (OIDC / SAML SSO)"]
    psp["Payment Service Provider (PCI DSS Scope)"]
    email["Transactional Email / SMS Gateway"]
    tax["Tax Calculation Engine"]
    accounting["External Accounting / ERP"]
    obs["Observability Platform (OTel / SIEM)"]

    customer -- "HTTPS / Browser" --> system
    staff -- "HTTPS + SSO / MFA" --> system
    mobileUser -- "HTTPS / TLS 1.3" --> system

    system -- "OIDC Authorization Code + PKCE" --> idp
    system -- "Signed API + Webhooks" --> psp
    system -- "TLS API" --> email
    system -- "TLS API (timeout + fallback)" --> tax
    system -- "Scheduled Export / Webhook" --> accounting
    system -- "Logs / Metrics / Traces (redacted)" --> obs
```

---

## 4. Actors & Roles

| Actor | Type | Auth Mechanism | Primary Goals | Data Sensitivity |
|---|---|---|---|---|
| `[Customer User]` | External | `[OIDC / Session Cookie + optional MFA]` | `[Self-service portal, billing, workflow actions]` | `[Tenant-scoped PII]` |
| `[Tenant Admin]` | External | `[SSO / Mandatory MFA]` | `[Manage members, roles, billing, API keys]` | `[Tenant-scoped PII + Audit]` |
| `[Internal Support]` | Internal | `[Corp SSO + MFA + JIT Elevation]` | `[Scoped read-only troubleshooting, never raw secrets]` | `[Cross-tenant gated + audited]` |
| `[Webhook Sender]` | System | `[HMAC-SHA256 + timestamp replay window]` | `[Deliver payment/delivery state transitions]` | `[Financial / state events]` |

---

## 5. External System Dependencies

| External System | Direction | Protocol & Auth | Criticality | Failure Mode & Degradation | Data Exchanged (Minimized) |
|---|---|---|---|---|---|
| `[Identity Provider]` | Outbound | OIDC / SAML over TLS | Tier 0 | Cached JWKS allows existing session verification; new logins fail closed | Subject ID, email, verified groups |
| `[Payment Provider]` | Bi-dir | REST + HMAC webhooks | Tier 0 | Queue outbound commands; reconcile via idempotent polling if webhooks lag | Tokenized payment ref, minor units, currency |
| `[Email / SMS]` | Outbound | REST API key (rotated) | Tier 2 | Retry via async outbox queue with exponential backoff | Template ID, recipient, non-sensitive vars |
| `[Tax Engine]` | Outbound | REST API | Tier 1 | Block invoice finalization or flag draft for retry (never invent tax) | Jurisdiction, net minor units, tax code |
| `[Observability / SIEM]` | Outbound | OTLP / HTTPS | Tier 2 | Local ring buffer + drop metric; never block request path | Structured events with PII redacted |

---

## 6. Compliance, Data Residency & Threat Surface

- **Regulatory Scope:** `[GDPR | SOC 2 | ISO 27001 | PCI DSS SAQ A | HIPAA | GST / VAT e-invoicing]`
- **Primary Data Residency:** `[Region(s)]`
- **PII / Regulated Fields:** `[List categories; confirm encryption at rest and masking in logs]`
- **Highest-Risk Trust Boundaries:**
  1. Unauthenticated edge → Auth/API gateway (DDoS, credential stuffing, SSRF)
  2. Authenticated tenant user → Multi-tenant core (BOLA / IDOR / horizontal escalation)
  3. External webhook → Ledger / order state (spoofing, replay, double-processing)
  4. Internal support tooling → Tenant data (excessive privilege, unlogged access)

---

## 7. Open Questions & Assumptions

| ID | Question / Assumption | Owner | Due Date | Status |
|---|---|---|---|---|
| `Q-01` | `[Example: Does EU tenant data require dedicated regional database isolation?]` | `[Architect]` | `[YYYY-MM-DD]` | `[Open]` |
