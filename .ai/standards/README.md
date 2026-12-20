# Engineering Rules & Standards — Canonical Index

> **Base Contract:** All standards inherit [base-contract.md](./base-contract.md) and [AGENTS.md](../../AGENTS.md).  
> **Zero Duplication Rule:** Each engineering concern has **one canonical owner document**. This index routes to existing authoritative specs across `developer-os` without duplicating content.

---

## 1. Architecture & Design Principles

| Standard | Canonical Source | Companion Cross-References |
|---|---|---|
| Clean Architecture | [../architecture/clean-architecture.md](../architecture/clean-architecture.md) | [../architecture/ports-and-adapters.md](../architecture/ports-and-adapters.md), [../../architecture/modular-monolith.md](../../architecture/modular-monolith.md) |
| SOLID | [../architecture/solid.md](../architecture/solid.md) | [../architecture/design-patterns.md](../architecture/design-patterns.md), [../architecture/anti-patterns.md](../architecture/anti-patterns.md) |
| KISS / DRY / YAGNI | [./design-principles.md](./design-principles.md) | [../rules/clean-code.md](../rules/clean-code.md), [../architecture/refactoring-catalog.md](../architecture/refactoring-catalog.md) |
| Feature-Driven Architecture | [./feature-driven-architecture.md](./feature-driven-architecture.md) | [./folder-structure.md](./folder-structure.md), [../frontend/folder-structure.md](../frontend/folder-structure.md) |
| Domain-Driven Design (DDD) | [../architecture/ddd-tactical.md](../architecture/ddd-tactical.md) | [../architecture/cqrs.md](../architecture/cqrs.md), [../domains/billing.md](../domains/billing.md) |
| Repository Pattern | [../backend/repository-pattern.md](../backend/repository-pattern.md) | [../database/schema-design.md](../database/schema-design.md) |
| Service Layer | [../backend/service-layer.md](../backend/service-layer.md) | [../backend/error-handling.md](../backend/error-handling.md) |
| Folder Structure Standards | [./folder-structure.md](./folder-structure.md) | `./folder-structures/*.md` (11 stack/domain layouts) |
| Naming Conventions | [./naming.md](./naming.md) | [../database/naming.md](../database/naming.md), [./code-style.md](./code-style.md) |

---

## 2. API, Security & Platform Controls

| Standard | Canonical Source | Companion Cross-References |
|---|---|---|
| API Standards | [./api-standards.md](./api-standards.md) | [../backend/openapi.md](../backend/openapi.md), [../../checklists/api-design.md](../../checklists/api-design.md) |
| REST Standards | [../backend/api-design.md](../backend/api-design.md) | [./versioning-standards.md](./versioning-standards.md), [./error-standards.md](./error-standards.md) |
| Authentication | [../security/authentication.md](../security/authentication.md) | [../backend/auth.md](../backend/auth.md), [../security/passwords.md](../security/passwords.md), [../security/sessions.md](../security/sessions.md) |
| Authorization | [../security/authorization-rbac-abac.md](../security/authorization-rbac-abac.md) | [../security/multi-tenant-isolation.md](../security/multi-tenant-isolation.md) |
| JWT | [../security/jwt.md](../security/jwt.md) | [../security/cryptography.md](../security/cryptography.md) |
| RBAC | [../security/authorization-rbac-abac.md](../security/authorization-rbac-abac.md) | [../domains/saas-multi-tenant.md](../domains/saas-multi-tenant.md) |
| Logging | [./logging-standards.md](./logging-standards.md) | [../security/logging.md](../security/logging.md), [../devops/observability-otel.md](../devops/observability-otel.md) |
| Error Handling | [./error-standards.md](./error-standards.md) | [../rules/error-handling.md](../rules/error-handling.md), [../backend/error-handling.md](../backend/error-handling.md) |
| Validation | [../backend/validation.md](../backend/validation.md) | [../security/api-security.md](../security/api-security.md), [../frontend/forms.md](../frontend/forms.md) |
| Environment Variables | [./env-config-standards.md](./env-config-standards.md) | [../backend/config.md](../backend/config.md), [../devops/environments-config.md](../devops/environments-config.md) |
| Secrets Management | [../security/secrets.md](../security/secrets.md) | [../../.gitleaks.toml](../../.gitleaks.toml), [../security/supply-chain.md](../security/supply-chain.md) |
| Configuration Management | [./env-config-standards.md](./env-config-standards.md) | [../devops/environments-config.md](../devops/environments-config.md) |
| Dependency Management | [./dependency-standards.md](./dependency-standards.md) | [../security/supply-chain.md](../security/supply-chain.md), [../php/composer-dependencies.md](../php/composer-dependencies.md) |
| Versioning | [./versioning-standards.md](./versioning-standards.md) | [./release-standards.md](./release-standards.md) |

---

## 3. Collaboration, Quality & Review Standards

| Standard | Canonical Source | Companion Cross-References |
|---|---|---|
| Git Strategy | [./git.md](./git.md) | [../../docs/branch-strategy.md](../../docs/branch-strategy.md) |
| Branch Strategy | [./branching.md](./branching.md) | [../../docs/branch-strategy.md](../../docs/branch-strategy.md) |
| Commit Convention | [./commit-conventions.md](./commit-conventions.md) | [../../commitlint.config.js](../../commitlint.config.js), [../../.gitmessage](../../.gitmessage) |
| Pull Request Standards | [./pull-request-standards.md](./pull-request-standards.md) | [../../.github/PULL_REQUEST_TEMPLATE.md](../../.github/PULL_REQUEST_TEMPLATE.md), [../../checklists/pre-pr.md](../../checklists/pre-pr.md) |
| Code Review Standards | [../reviews/pr-review.md](../reviews/pr-review.md) | [../workflows/code-review.md](../workflows/code-review.md) |
| Security Review Standards | [../reviews/security-review.md](../reviews/security-review.md) | [../security/owasp-checklist.md](../security/owasp-checklist.md), [../../checklists/security-audit.md](../../checklists/security-audit.md) |
| Performance Review Standards | [../reviews/performance.md](../reviews/performance.md) | [../performance/README.md](../performance/README.md) |
| Accessibility Standards | [../ui-ux/accessibility-wcag.md](../ui-ux/accessibility-wcag.md) | [../frontend/accessibility.md](../frontend/accessibility.md), [../../checklists/accessibility-wcag.md](../../checklists/accessibility-wcag.md) |
| UI Standards | [../ui-ux/README.md](../ui-ux/README.md) | [../ui-ux/design-tokens.md](../ui-ux/design-tokens.md), [../ui-ux/components-anatomy.md](../ui-ux/components-anatomy.md) |
| UX Standards | [../ui-ux/ux-states.md](../ui-ux/ux-states.md) | [../ui-ux/forms-ux.md](../ui-ux/forms-ux.md), [../ui-ux/crm-erp-dashboard-ux.md](../ui-ux/crm-erp-dashboard-ux.md) |
| Testing Standards | [./testing-standards.md](./testing-standards.md) | [../testing/README.md](../testing/README.md), [../../docs/testing-guide.md](../../docs/testing-guide.md) |
| Documentation Standards | [./documentation-standards.md](./documentation-standards.md) | [../../docs/templates/README.md](../../docs/templates/README.md) |

---

## 4. Stack-Specific Standards

| Standard | Canonical Source | Companion Cross-References |
|---|---|---|
| React Standards | [../frontend/react-standards.md](../frontend/react-standards.md) | [../rules/react.md](../rules/react.md) |
| Next.js Standards | [../frontend/nextjs-standards.md](../frontend/nextjs-standards.md) | [../rules/nextjs.md](../rules/nextjs.md) |
| React Native Standards | [../rules/react-native.md](../rules/react-native.md) | [../react-native/expo.md](../react-native/expo.md), [../react-native/cli.md](../react-native/cli.md) |
| Node.js Standards | [../backend/nodejs.md](../backend/nodejs.md) | [../rules/nodejs.md](../rules/nodejs.md) |
| Express Standards | [../backend/express.md](../backend/express.md) | [../rules/express.md](../rules/express.md) |
| PHP Standards | [../php/php-8-standards.md](../php/php-8-standards.md) | [../rules/php.md](../rules/php.md), [../php/laravel-architecture.md](../php/laravel-architecture.md) |
| MySQL Standards | [../database/mysql.md](../database/mysql.md) | [./database-standards.md](./database-standards.md) |
| PostgreSQL Standards | [../database/postgresql.md](../database/postgresql.md) | [../database/multi-tenancy-rls.md](../database/multi-tenancy-rls.md) |

---

## 5. Delivery, Containers & CI/CD Standards

| Standard | Canonical Source | Companion Cross-References |
|---|---|---|
| Release Standards | [./release-standards.md](./release-standards.md) | [../../docs/release-workflow.md](../../docs/release-workflow.md), [../../checklists/pre-release.md](../../checklists/pre-release.md) |
| Deployment Standards | [./deployment-standards.md](./deployment-standards.md) | [../../docs/deployment-standards.md](../../docs/deployment-standards.md), [../devops/zero-downtime-deploy.md](../devops/zero-downtime-deploy.md) |
| Docker Standards | [./docker-standards.md](./docker-standards.md) | [../../docker/security-hardening.md](../../docker/security-hardening.md), [../../docker/README.md](../../docker/README.md) |
| CI/CD Standards | [./cicd-standards.md](./cicd-standards.md) | [../devops/cicd-pipelines.md](../devops/cicd-pipelines.md), [../../.github/workflows/README.md](../../.github/workflows/README.md) |
