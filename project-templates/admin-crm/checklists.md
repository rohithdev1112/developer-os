# Admin CRM Starter Pack — Operational Checklists

> **Companion:** [./blueprint.md](./blueprint.md) · [Admin CRM Stack Standard](../../stack-standards/domains/admin-crm.md) · [Security Audit Checklist](../../checklists/security-audit.md)

---

## 1. Dependency Checklist

- [ ] Runtime versions pinned (Node.js >= 22 LTS + pnpm >= 9, PostgreSQL 16/17, Redis 7+); lockfile frozen in CI.
- [ ] Standards-compliant workforce OIDC/SAML SSO + WebAuthn/FIDO2 MFA libraries vetted.
- [ ] Streaming CSV/XLSX writer installed for memory-safe replica exports (with formula-neutralization helper).
- [ ] Schema validator (Zod) active on all `/internal/v1/*` routes, approval payloads, bulk diffs, and env configs.
- [ ] Zero shared public-router bundles exposing admin UI components or internal endpoint metadata to customer builds.
- [ ] Dependency audit (`pnpm audit` / Dependabot / Renovate) active with zero unresolved critical/high CVEs.
- [ ] External AI skills bound via [registry.json](../../.ai/skills/registry.json) — zero copied skill repos.

---

## 2. Security Checklist

- [ ] Isolated internal control-plane origin deployed behind corporate VPN / Zero-Trust proxy + mTLS + IaC-managed IP allow-list (fails closed with `403` and security alert).
- [ ] Workforce SSO + hardware-key MFA (WebAuthn/FIDO2) enforced; zero local password bypasses enabled in production.
- [ ] Session lifetimes capped (`<= 8 hr` absolute, `<= 15–30 min` idle); step-up MFA required before impersonation, approvals, and high-row exports.
- [ ] Least-privilege narrow internal roles enforced; elevated `super_admin` access strictly time-bound JIT with ticket justification and auto-expiry.
- [ ] Maker-checker dual control (`creator_id !== approver_id`) enforced on tenant suspension/delete, credits/refunds above threshold, manual ledger edits, mass plan overrides, SSO resets, and large PII exports.
- [ ] Break-glass impersonation enforces authorized role, `ticket_ref`, `<= 30 min` TTL, un-dismissible banner, dual-actor WORM audit, and hard-blocks password/MFA/SSO, API keys/webhooks, bank/payout edits, tenant delete, and full PII export.
- [ ] Cross-tenant directory masks PII by default; reveal-on-reason logs `operator_id`, target record, and `ticket_ref`.
- [ ] DLP export pipeline enforces permission + reason + step-up MFA, neutralizes formula characters (`=`, `+`, `-`, `@`, tab, CR), watermarks outputs, serves via single-use/short-lived signed URLs (`<= 15–60 min`) from private auto-expiring storage, and alerts on anomalous volume/off-hours spikes.
- [ ] Security headers enforced: `SameSite=Strict`, anti-CSRF, `X-Frame-Options: DENY`, `X-Robots-Tag: noindex, nofollow`, strict CSP.
- [ ] Append-only WORM audit storage has `UPDATE`/`DELETE` revoked and streams live to external SIEM; `gitleaks` clean.
- [ ] Full [security-audit.md](../../checklists/security-audit.md) and [owasp-asvs.md](../../checklists/owasp-asvs.md) verified.

---

## 3. Performance Checklist

- [ ] Cross-tenant adoption, MRR-at-risk, fraud, and SLA dashboards query read replicas or pre-aggregated rollups (zero load on live customer Primary DB).
- [ ] Cross-tenant search enforces minimum query length, indexed lookup fields (tenant ID, slug, normalized email, invoice number), strict result caps, and server-side pagination.
- [ ] Bulk operations execute in throttled async chunks with per-tenant pacing, progress telemetry, cancellation, and DLQ handling.
- [ ] High-volume SLA queues, directory tables, and audit streams use virtualized grids and cursor pagination.
- [ ] CSV/XLSX exports stream directly from read replicas to private object storage inside workers (zero full-dataset buffering in API memory).
- [ ] Critical internal directory and SLA queries verified with `EXPLAIN ANALYZE`.

---

## 4. Testing Checklist

- [ ] Network-gate tests verify non-allow-listed IPs, missing mTLS/Zero-Trust assertions, missing MFA claims, and expired idle sessions fail closed (`401`/`403`).
- [ ] Super-RBAC & maker-checker tests verify `ops_viewer` cannot mutate, JIT elevation expires automatically, and self-approval returns `403`.
- [ ] Impersonation boundary tests verify missing `ticket_ref` fails, TTL expiry kills token, dual-actor logs capture both IDs on every read/write, and every hard-blocked mutation returns `403`.
- [ ] Bulk operation tests verify dry-run preview count accuracy, row-cap enforcement, approval threshold gate, partial-failure checkpointing/retry, mid-run pause/cancel, and rollback snapshot restoration.
- [ ] CSV/XLSX export DLP tests verify step-up MFA gate, formula-injection neutralization, watermarking metadata, signed URL expiry, and mandatory audit log emission.
- [ ] PII-masking tests verify list/search APIs return masked fields by default and explicit reveal writes an audit row with `ticket_ref`.
- [ ] SLA queue tests verify timer pause/resume math, breach escalation triggers, and optimistic lock conflict handling when two agents claim one ticket.

---

## 5. Deployment Checklist

- [ ] Isolated origin, DNS, VPN/Zero-Trust proxy, mTLS certs, and IaC-managed IP allow-list verified prior to launch.
- [ ] Workforce SSO metadata, hardware-key MFA policy, and zero-local-bypass flag verified in production.
- [ ] Narrow RBAC matrix, JIT duration, maker-checker approval thresholds, and impersonation kill-switch signed off by Security owner.
- [ ] Private auto-expiring export bucket lifecycle policy configured (auto-delete expired CSV/XLSX artifacts).
- [ ] WORM audit store immutability grants verified and live SIEM forwarding + anomaly alert rules tested.
- [ ] Hardened non-root containers, health/readiness probes, and security headers verified per [docker/security-hardening.md](../../docker/security-hardening.md).
- [ ] Backup/restore and disaster-recovery drill verified per [disaster-recovery.md](../../checklists/disaster-recovery.md).

---

## 6. Documentation Checklist

- [ ] `README.md` accurately documents isolated plane architecture, quickstart, env setup, and distinction from customer-facing `crm`.
- [ ] OpenAPI 3.1 contract covers `/internal/v1/*` routes, dual-control approval schemas, dry-run bulk endpoints, and RFC 9457 error codes.
- [ ] ADRs recorded for IP CIDR strategy, JIT TTL, maker-checker thresholds, impersonation customer opt-in policy, export retention TTL, and SLA targets.
- [ ] Runbooks published for impersonation kill-switch, bulk-job rollback/recovery, anomalous export incident response, and SIEM lag alerts.
- [ ] `.env.example` lists placeholder-only variables with zero production CIDRs, tokens, or secrets.
- [ ] `.ai/memory/project-standards.md` maintained with repo-specific rules and verification commands.

---

## 7. Definition of Done Checklist

- [ ] Strictly isolated from customer-facing `crm` — zero public routes, zero weakened network/auth/DLP/maker-checker gates.
- [ ] Lint, format, typecheck, unit, network-gate, maker-checker, impersonation-block, bulk, DLP, security scan, and production build all pass in CI.
- [ ] PR reviewed and approved (2 approvals including Security `CODEOWNERS` for `network-gate/`, `step-up/`, `audit/`, `impersonation/`, `approvals/`, and `exports/`).
- [ ] [security-audit.md](../../checklists/security-audit.md), [owasp-asvs.md](../../checklists/owasp-asvs.md), and [production-launch.md](../../checklists/production-launch.md) signed off.
- [ ] Diff inspected: minimal, scoped, zero stray logs/secrets/unmasked PII fixtures/unrelated lockfile churn.
- [ ] Docs, OpenAPI contract, ADRs, and runbooks updated in the same PR.
