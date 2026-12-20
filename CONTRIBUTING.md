# Contributing to Developer OS

This repository is the permanent engineering baseline for all downstream projects. Every change carries multiplier impact—treat edits with production-system rigor.

## Contribution Standards

1. **Follow [AGENTS.md](./AGENTS.md)** and [docs/branch-strategy.md](./docs/branch-strategy.md).
2. **No placeholders, stubs, or demo code.** Every rule, template, workflow, script, and checklist must be complete, actionable, and verified.
3. **One logical concern per PR.** Separate structural reorganization from rule changes.
4. **Security rules require explicit review.** Changes to `.ai/security/`, `mcp/security-policy.md`, `SECURITY.md`, or `.github/workflows/` require security-owner sign-off.
5. **Architecture changes require an ADR.** Any rule that alters default architecture or weakens an existing gate requires an ADR under `architecture/adr/`.

## Commit Convention

Use Conventional Commits enforced by `commitlint.config.js`:

```text
<type>(<scope>): <imperative summary>
```

Allowed types: `feat`, `fix`, `docs`, `chore`, `refactor`, `security`, `ci`, `test`, `perf`, `build`.

Examples:
- `feat(templates): add hardened php-fpm-nginx multi-stage dockerfile`
- `security(mcp): restrict database mcp servers to read-only roles`
- `docs(billing): specify idempotency key retention for webhook replays`

## Verification Before Opening a PR

```powershell
pwsh -File ./scripts/validate-repo.ps1
```

Checks enforced:
- No empty or stub markdown files.
- Valid JSON/YAML syntax across configs, `.vscode/`, `mcp/`, and `.github/workflows/`.
- No broken internal markdown links.
- No secrets detected by gitleaks rules.
- Markdown formatting and lint pass.

## Review Process

Every PR must pass:
- Automated validation & security CI checks
- `.ai/reviews/pr-review.md` checklist
- Explicit update to `CHANGELOG.md` for user-visible changes
