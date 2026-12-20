# Pre-PR Checklist

Copy into Pull Request descriptions and verify every applicable gate before requesting review.

---

## Architecture & Scope `[BLOCKER]`

- [ ] Change stays focused on one logical concern (`< 400` net lines target; split refactors/migrations if larger).
- [ ] Clean Architecture & module boundary rules preserved (no forbidden cross-module internal imports or direct DB access from controllers).
- [ ] Architectural changes, weakened gates, or new core dependencies include an approved ADR under `architecture/adr/`.

## Security & Authorization `[BLOCKER]`

- [ ] Every new/modified endpoint, Server Action, resolver, or job enforces **server-side AuthN + AuthZ + tenant scope**.
- [ ] External inputs (`body`, `query`, `params`, headers, env vars, webhooks, files) are strictly validated with allowlist schemas (Zod / FormRequest / DTO).
- [ ] Parameterized queries only; no dynamic raw SQL/NoSQL operator injection or client-supplied `tenantId`/`role`/`price`.
- [ ] Sensitive actions emit structured, redacted audit log events (zero secrets, tokens, passwords, PAN/CVV, or excessive PII).
- [ ] Negative security tests added for auth, cross-tenant IDOR/BOLA, escalation, and invalid input/signature cases.

## Data Integrity & Reliability `[HIGH]`

- [ ] Database migrations follow expand-contract safety (see [Database Migration Checklist](./database-migration.md)).
- [ ] Non-idempotent mutations support `Idempotency-Key` / unique constraints; concurrent updates use optimistic locking or deterministic row locks.
- [ ] Outbound HTTP/RPC calls define explicit timeouts, safe retries, and failure handling.
- [ ] Money/tax/ledger changes use exact integer minor units or fixed-precision decimals (`NUMERIC` / `BigInt` / `BigDecimal`) with balanced double-entry tests.

## Frontend / UI (If Applicable) `[HIGH]`

- [ ] All four UI states handled explicitly: loading, empty, error, success.
- [ ] Keyboard navigation, focus management, contrast, and `prefers-reduced-motion` verified (see [Accessibility Checklist](./accessibility-wcag.md)).
- [ ] No tokens stored in `localStorage`/`AsyncStorage`; no untrusted HTML sinks.

## Verification & Documentation `[BLOCKER]`

- [ ] Automated CI checks green: validate, lint, typecheck, unit/integration tests, `gitleaks`, dependency audit.
- [ ] PR description states **what**, **why**, **how verified** (exact commands/output), **risks/rollback**, and screenshots/video for UI changes.
- [ ] Docs, OpenAPI spec, `.env.example` (placeholders only), and `CHANGELOG.md` updated where behavior/contracts changed.
- [ ] Full `git diff` self-reviewed (including all AI-generated lines).
