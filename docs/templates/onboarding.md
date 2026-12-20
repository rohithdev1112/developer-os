# Engineer Onboarding Guide: [Project / Team Name]

- **Owner:** `[Team Lead / Buddy]`
- **Last Verified:** `[YYYY-MM-DD]` (re-run setup from scratch every quarter)

---

## 1. Access & Tooling (Day 1)

- [ ] GitHub org/repo access + branch protection awareness + 2FA/SSO enabled.
- [ ] Secret manager / dev env access (never receive secrets via chat/email!).
- [ ] Issue tracker, CI/CD dashboard, staging observability/logs (read-only by default).
- [ ] Local runtimes installed: Node (`>= 22`), `pnpm` (`>= 9`), Docker Desktop, PHP `8.3+`/Composer (if applicable), `gitleaks`, `pwsh`.
- [ ] VS Code profile configured per [`docs/vscode.md`](../vscode.md).

## 2. Local Environment Setup (< 30 Minutes)

```bash
git clone <repo-url>
cd <repo>
cp .env.example .env.local   # populate local dev values ONLY
pnpm install --frozen-lockfile
npx lefthook install         # installs pre-commit secret scan & checks
docker compose up -d         # local Postgres / Redis / mailhog
pnpm db:migrate
pnpm db:seed
pnpm validate
pnpm dev
```

Verify health endpoint responds `200 OK`, login works with seeded non-production user, and tests pass locally.

## 3. Must-Read Architecture & Standards (Days 1–3)

1. [`AGENTS.md`](../../AGENTS.md) — non-negotiable coding, security, and AI agent rules.
2. [`architecture/README.md`](../../architecture/README.md) + project C4 Context/Container diagrams & ADRs.
3. [`docs/security-baseline.md`](../security-baseline.md) — auth, tenant RLS, secrets, input validation.
4. [`docs/branch-strategy.md`](../branch-strategy.md) & [`docs/testing-guide.md`](../testing-guide.md).
5. Key domain spec (`crm`, `erp`, `billing`, `mobile`, `3d`) inside `.ai/domains/`.

## 4. Key Environments & Operational Boundaries

| Environment | Purpose | Data Rules | Deploy Trigger |
|---|---|---|---|
| `local` | Dev & unit/integration tests | Synthetic seed data only | Manual |
| `staging` | Pre-release QA, E2E, migrations | Anonymized/synthetic data only (never raw prod PII!) | Merge / RC |
| `production` | Live customer traffic | Encrypted, audited, least-privilege JIT | Tagged release + canary |

## 5. First Week Milestones

- [ ] **Day 1:** Local stack boots, tests pass, read core ADRs.
- [ ] **Day 2:** Shadow 1 PR review using [`checklists/pre-pr.md`](../../checklists/pre-pr.md) + 1 staging deploy/logs walkthrough.
- [ ] **Day 3–4:** Ship a small, real good-first PR with tests and Conventional Commit title.
- [ ] **Day 5:** Note every confusing step in this doc and open a small docs-improvement PR.

## 6. Who to Ask

| Area | Contact / Channel |
|---|---|
| Architecture / ADRs | `[#arch / Name]` |
| Security / Permissions / Secrets | `[#security / Name]` |
| CI/CD / Infra / On-Call | `[#platform / Name]` |
| Domain / Product Rules | `[#product / Name]` |
