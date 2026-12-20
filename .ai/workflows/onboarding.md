# Workflow: Engineer & AI Agent Onboarding

> **Purpose:** Get a new human engineer or AI coding agent productive, security-aligned, and shipping verified PRs within their first day — with zero guesswork or undocumented setup traps.  
> **Note:** Verify every script/path below against the target project's `README.md`, `package.json`, `Makefile`, and `.env.example`.

---

## Entry Criteria

- [ ] Repo access, SSO/MFA enabled, and least-privilege dev permissions provisioned (zero shared prod credentials).
- [ ] Runtime baseline available: Node.js `>= 22`, `pnpm >= 9`, PHP `>= 8.3` (if PHP repo), Docker / Testcontainers (for real-DB integration tests), Git hooks enabled.

---

## Onboarding Phases

### Phase 1 — Read Canonical Contracts (15 min)
1. [../../AGENTS.md](../../AGENTS.md) — universal engineering contract & precedence order.
2. [../memory/project-standards.md](../memory/project-standards.md) — runtime floor & Definition of Done.
3. [../memory/forbidden-patterns.md](../memory/forbidden-patterns.md) — zero-tolerance anti-patterns (`S1`–`S14`, `D1`–`D6`, `Q1`–`Q8`).
4. [../memory/domain-glossary.md](../memory/domain-glossary.md) & [../memory/architecture-decisions.md](../memory/architecture-decisions.md) — core terminology & settled choices.
5. Matching stack context under `.ai/contexts/` and domain spec under `.ai/domains/`.

### Phase 2 — Local Environment & Tooling Verification (30 min)
1. Install dependencies from locked files (`pnpm install --frozen-lockfile` / `composer install`).
2. Copy `.env.example` → `.env.local` using **local-only dummy values** (never copy prod `.env`).
3. Verify git hooks (`lefthook` / pre-commit secret scanning) are active — never run `--no-verify`.
4. Confirm local services boot (PostgreSQL/MySQL/MongoDB/Redis via Docker Compose) and run migrations + safe synthetic seed.

### Phase 3 — Run Baseline Health Gates
```bash
# developer-os meta-repo checks:
pnpm run validate
pnpm run format:check
pnpm run lint
pnpm run biome:check
pnpm run secrets:scan

# Typical application repo checks:
pnpm exec tsc --noEmit
pnpm test
pnpm run build
```

### Phase 4 — First Safe Contribution (Day 1–3)
1. Pick a small, well-scoped ticket (doc fix, missing regression test, minor bug fix, or small UI state improvement).
2. Follow [bug-fix.md](./bug-fix.md) or [new-feature.md](./new-feature.md).
3. Submit PR using [pr-checklist.md](../templates/pr-checklist.md) and walk through [code-review.md](./code-review.md).

---

## Exit Criteria (Human & AI Ready)

- [ ] Local validation/lint/test/build checks run green end to end.
- [ ] Engineer/agent can identify: (a) how auth & tenant scoping are enforced, (b) where migrations live, (c) how RFC 9457 errors are returned, (d) how to run real-DB integration tests, and (e) who approves security/DB changes (`.github/CODEOWNERS`).
- [ ] First small PR merged following CI and review standards without bypassed hooks.
