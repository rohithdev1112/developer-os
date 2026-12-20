# Operational AppSec Review Checklist

> **Purpose:** Day-to-day PR, architecture, and deployment security review guide for engineers and reviewers. Pair with [owasp-checklist.md](./owasp-checklist.md) for full release gating.

---

## 1. Threat Model Triage (Before Coding)
- [ ] What new trust boundaries are crossed (browser, partner API, webhook, queue, storage, DB, MCP)?
- [ ] What assets are touched (credentials, PII, tenant records, money, admin privileges, infra)?
- [ ] What happens if a caller modifies every ID, omits every header, replays the request 100×, or sends 10 MB of malformed JSON?
- [ ] Does this feature introduce any outbound network fetch, file parse, HTML render, shell call, or dynamic query?

---

## 2. Pull Request Diff Audit

### Boundary & Input Handling
- [ ] Every external payload validated by Zod / FormRequest / typed DTO at the controller edge.
- [ ] Unknown object keys rejected (`.strict()`) or explicitly dropped before persistence.
- [ ] Numbers checked for bounds (`int`, `min`, `max`, finite); strings checked for length, trimming, and allowed charset/format.
- [ ] URLs validated for scheme (`https:`), host allowlist, and redirect safety before fetching or redirecting.

### Identity & Access Control
- [ ] AuthN middleware applied at router/framework default layer (not opt-in per handler).
- [ ] AuthZ checks actor permission **and** resource ownership **and** `tenantId` server-side.
- [ ] `userId`, `tenantId`, `role`, `price`, and `status` come exclusively from server state / verified session — never request payloads.
- [ ] Elevated actions (password/email change, API key create, role grant, billing payout, delete tenant) require recent re-authentication or MFA step-up.

### Data & Injection Safety
- [ ] Parameterized SQL / bound ORM queries only; zero raw string interpolation into SQL, Mongo filters, shell commands, or templates.
- [ ] Dynamic `ORDER BY`, filter field names, and sort directions checked against closed allowlists.
- [ ] Explicit `select` projection on queries returning API responses.
- [ ] Transactions wrap multi-step writes; optimistic lock (`version`) or conditional `UPDATE` prevents race conditions.

### Secrets, Crypto & Errors
- [ ] Zero hardcoded secrets, API keys, JWT signing keys, or connection URIs in code, tests, fixtures, or docs.
- [ ] Cryptographic primitives imported from vetted standard libraries (`node:crypto`, `sodium_*`, `libsodium`, AWS KMS).
- [ ] Errors return clean RFC 9457 Problem Details with correlation ID; zero stack traces, table names, or raw exception messages.
- [ ] No empty `catch {}` blocks or fail-open auth/validation fallbacks.

### Frontend & Mobile
- [ ] Zero unsafe DOM sinks (`dangerouslySetInnerHTML`, `innerHTML`, `v-html`, `document.write`) on unescaped data.
- [ ] Zero auth tokens/JWTs stored in `localStorage`, `sessionStorage`, or unencrypted mobile `AsyncStorage`.
- [ ] External links with `target="_blank"` include `rel="noopener noreferrer"`.
- [ ] PostMessage handlers verify `event.origin` strictly and validate message schema.

---

## 3. Infrastructure & Deployment Audit
- [ ] TLS 1.2+ (1.3 preferred) terminated cleanly; HTTP redirects `301` to HTTPS.
- [ ] Security headers match [headers.md](./headers.md) on both app pages and API responses.
- [ ] Database, Redis, queue, and internal metrics endpoints are NOT publicly reachable from the internet.
- [ ] Container runs non-root, pinned image digest/tag, read-only rootfs, minimal OS packages.
- [ ] Backups encrypted at rest, immutable/versioned, and restore-tested quarterly.
- [ ] Least-privilege IAM roles (no `*:*` policies); short-lived OIDC tokens for CI/CD instead of static keys.

---

## 4. Security Review Finding Format

Report every finding using this structure:

```markdown
**[SEVERITY]** Title — `path/to/file.ts:42`
- **Category:** CWE-639 / OWASP API1:2023 (BOLA)
- **Exploit Scenario:** Authenticated user in Tenant A sends `GET /api/v1/documents/<tenantB-id>` and receives Tenant B's document because `tenantId` is omitted from the `where` clause.
- **Remediation:** Add `tenantId: req.auth.tenantId` to the repository query and return `404` when null.
- **Regression Test:** Add integration test asserting Tenant A token against Tenant B document ID returns `404`.
```

---

## 5. Automated CI Security Gates

- [ ] Secret scan: `gitleaks detect --config .gitleaks.toml`
- [ ] SAST: Semgrep / CodeQL (OWASP + custom tenant-scope rules)
- [ ] SCA: `pnpm audit --audit-level=high` / `composer audit` / Trivy
- [ ] Container scan: Trivy / Grype (`CRITICAL,HIGH` fail gate)
- [ ] DAST (staging): OWASP ZAP baseline / API scan against OpenAPI spec
- [ ] Negative security unit & integration test suite green
