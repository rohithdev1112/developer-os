# Operational Execution Checklists

Copy-paste engineering gates organized by delivery stage, risk domain, and technology stack. Paste the relevant checklist directly into your PR description, release ticket, or security review before shipping.

**Gate Semantics:**
- **`[BLOCKER]`** — Hard stop. Cannot merge, release, or launch until checked or formally exempted via approved ADR.
- **`[HIGH]`** — Strong production requirement. Fix before launch or track with dated compensating control.
- **`[STANDARD]`** — Senior engineering polish and operational hygiene.

---

## Delivery Lifecycle Checklists

| Checklist | When to Run |
|---|---|
| [Pre-Commit](./pre-commit.md) | Before every local commit |
| [Pre-PR](./pre-pr.md) | Before requesting review on any Pull Request |
| [Pre-Release](./pre-release.md) | Before promoting a release candidate / tag to production |
| [Production Launch](./production-launch.md) | Before initial GA go-live of a new service or major module |
| [Disaster Recovery](./disaster-recovery.md) | Quarterly backup/restore drill & before launch of Tier 0 systems |

## Security & API / Data Checklists

| Checklist | Scope |
|---|---|
| [Security Audit](./security-audit.md) | Threat review, authz, injection, secrets, logging, supply chain |
| [OWASP ASVS L2](./owasp-asvs.md) | Structured verification baseline across ASVS Level 2 chapters |
| [API Design](./api-design.md) | REST contract, versioning, RFC 9457, idempotency, rate limits |
| [Database Migration](./database-migration.md) | Expand-contract safety, lock budgets, RLS, backfills, rollback |

## Frontend, Mobile, PHP & 3D Checklists

| Checklist | Scope |
|---|---|
| [Frontend UI](./frontend-ui.md) | 4-state discipline, forms, security, tokens, responsive QA |
| [Accessibility (WCAG 2.2 AA)](./accessibility-wcag.md) | Keyboard, screen reader, contrast, focus, motion, touch targets |
| [Web Performance](./performance-web.md) | Core Web Vitals (LCP/INP/CLS), JS budgets, caching, media |
| [SEO & Landing Page](./seo-landing-page.md) | Metadata, JSON-LD, conversion clarity, Core Web Vitals, social previews |
| [React Native Release](./react-native-release.md) | Signing, SecureStore, Hermes release profile, store compliance |
| [PHP Production](./php-production.md) | PHP 8.3+ strict, PHPStan, OPcache, PHP-FPM, Composer audit |
| [Three.js / R3F Performance](./threejs-performance.md) | GLB/KTX2, draw calls, disposal, context loss, fallbacks |

## Domain Compliance Checklists

| Checklist | Scope |
|---|---|
| [CRM & ERP Compliance](./crm-erp-compliance.md) | Record-level ABAC, immutable inventory/docs, fiscal periods, exports, GDPR |
| [Billing, PCI & Tax](./billing-pci-tax.md) | Minor units/decimal math, double-entry balance, webhooks, SAQ A, reconciliation |

---

## Related Pillars

- [Engineering Guides](../docs/README.md)
- [Architecture Blueprints & ADRs](../architecture/README.md)
- [AI Agent Contract](../AGENTS.md)
