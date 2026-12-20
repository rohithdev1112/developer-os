# Pre-Commit Checklist

Run locally before creating a commit. Most automated items are enforced by [`lefthook.yml`](../lefthook.yml).

---

## Security & Secret Hygiene `[BLOCKER]`

- [ ] No API keys, private keys, JWT secrets, passwords, `.env` values, or production connection strings staged (`gitleaks protect --staged`).
- [ ] No raw customer PII, real production dumps, or unredacted logs added to fixtures or docs.
- [ ] No `eval`, `innerHTML`, `dangerouslySetInnerHTML`, string-concatenated SQL, or disabled TLS verification introduced.

## Scope & Correctness `[BLOCKER]`

- [ ] Diff contains only changes required for this commit (zero unrelated formatting churn, dead commented code, or leftover `console.log`/`var_dump`/`dd()`).
- [ ] No `any`, silent `catch {}`, `@ts-ignore` without ticket, or floating promises.
- [ ] No new stub handlers, placeholder `TODO` bypasses, or hardcoded test credentials.

## Quality & Formatting `[HIGH]`

- [ ] Formatter (`prettier --check` / `biome check` / `pint --test`) passes on staged files.
- [ ] Linter and strict typecheck (`eslint`, `tsc --noEmit`, `phpstan`) pass for touched packages.
- [ ] Targeted unit tests covering the changed logic pass locally.
- [ ] Valid JSON/YAML/config syntax (`node ./scripts/validate-repo.mjs --json` if configs edited).

## Git Hygiene `[STANDARD]`

- [ ] Commit message follows Conventional Commits (`<type>(<scope>): <imperative summary>`).
- [ ] Lockfile changed **only** if dependencies were intentionally added, updated, or removed.
