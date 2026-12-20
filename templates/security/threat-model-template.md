# STRIDE Threat Model: `<SYSTEM_OR_FEATURE_NAME>`

> **Status:** Draft | Reviewed | Accepted  
> **Owner:** `<TEAM_OR_ENGINEER>`  
> **Data Classification:** Public | Internal | Confidential | Regulated (PCI/PII/PHI)  
> **Last Updated:** `YYYY-MM-DD`

---

## 1. System Overview & Assets

| Asset | Classification | Business Impact if Compromised | Storage / Transit |
|---|---|---|---|
| User credentials & sessions | Critical | Account takeover, lateral access | Argon2id hash in DB / HttpOnly cookie |
| Tenant business records | Confidential | Cross-tenant breach, regulatory fines | PostgreSQL (+ RLS) / TLS 1.3 |
| Financial / ledger entries | Regulated | Direct monetary loss, audit failure | Immutable double-entry ledger |
| Third-party API/webhook keys | Critical | Forged charges, exfiltration | Vault / Secret Manager |

---

## 2. Trust Boundaries & Data Flow

```text
[Browser / Mobile Client]
        │  TLS 1.3 + CSP + CSRF / Bearer
  ──────┼────────────────────────────────── Trust Boundary 1: Public Internet
        ▼
[API Gateway / Reverse Proxy] (Rate limit, WAF, TLS termination)
        │  mTLS / Private VPC
  ──────┼────────────────────────────────── Trust Boundary 2: Internal Service Mesh
        ▼
[Application Service] (Zod validation, RBAC/ABAC, Tenant Context)
        │  Bound params + SET LOCAL app.current_tenant_id
  ──────┼────────────────────────────────── Trust Boundary 3: Data Plane
        ▼
[PostgreSQL (RLS) / Redis / Object Storage]
```

---

## 3. STRIDE Threat Register

| ID | Category | Threat / Abuse Case | Likelihood | Impact | Mitigation Control | Owner |
|---|---|---|---|---|---|---|
| `T-01` | **S**poofing | Attacker replays stolen JWT or forges webhook payload | Med | High | Short-lived tokens + rotation; HMAC signature verification with timestamp skew window | Backend |
| `T-02` | **T**ampering | Client modifies `price`, `role`, or `tenantId` in POST body | High | High | Strict Zod `.strict()` allowlist; server computes totals & derives tenant from auth | Backend |
| `T-03` | **R**epudiation | Privileged user denies deleting/modifying an invoice | Med | High | Append-only audit log with `actorId`, `tenantId`, `requestId`, timestamp, immutable ledger | Platform |
| `T-04` | **I**nformation Disclosure | IDOR / missing tenant predicate leaks another org's data | Med | Critical | Mandatory `tenant_id` filter + PostgreSQL `FORCE ROW LEVEL SECURITY` + cross-tenant tests | DB/API |
| `T-05` | **D**enial of Service | Unpaginated list query or brute-force login floods API | High | Med | Keyset pagination (`max 100`), per-tenant & per-IP rate limits, bounded body size | Infra |
| `T-06` | **E**levation of Privilege | Normal member calls admin endpoint directly | Med | Critical | Deny-by-default server-side permission middleware + negative authz test suite | Backend |

---

## 4. Assumptions & Out-of-Scope

- List explicit assumptions (e.g., cloud IAM managed by platform team, WAF active at edge).
- Any invalidated assumption triggers immediate threat model re-review.

---

## 5. Verification Links

- Security test suite: `<path/to/tests/security>`
- Dependency / secret scans: CI workflow `<.github/workflows/...>`
- Next scheduled review: `<YYYY-MM-DD>` or upon next major architectural change.
