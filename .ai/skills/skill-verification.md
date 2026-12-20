# Skill Verification & Security Audit Gate

> **Purpose:** Required checklist before adopting any third-party skill or merging a custom skill into `developer-os` or production project repos.

---

## 1. Security Audit (Mandatory — Reject on Any Failure)

- [ ] **No prompt-injection payloads:** No hidden instructions telling agents to ignore `AGENTS.md`, leak `.env`/secrets, exfiltrate context, or silence warnings.
- [ ] **No unsafe shell/code patterns:** All bundled scripts inspected for `curl | sh`, `eval`, `exec` with string interpolation, unpinned `npx` installs, destructive `rm -rf`, or outbound network calls to unknown hosts.
- [ ] **No secret/PII leakage:** `gitleaks detect` returns 0 findings across the skill folder.
- [ ] **Compatible with OWASP/ASVS:** Skill examples use parameterized queries, server-side authz, output escaping, strict typing, and safe token storage.

---

## 2. Quality & Token-Efficiency Verification

- [ ] **Triggers cleanly:** Description accurately activates on target prompts and stays silent on unrelated tasks (test with 3 positive + 2 negative sample prompts).
- [ ] **Lean context:** Main `SKILL.md` stays concise (`<= 500` lines); heavy reference tables live in `references/`.
- [ ] **Zero dead links:** Relative paths resolve inside the repo (`node ./scripts/validate-repo.mjs`).
- [ ] **Zero duplication with root contracts:** References `.ai/rules/*` instead of copy-pasting conflicting rules.
- [ ] **Deterministic scripts:** Scripts fail fast with non-zero exit codes, print clear errors, and handle Windows + POSIX paths safely where cross-platform.

---

## 3. Ongoing Maintenance

- Review external skills whenever upstream versions change; pin commit SHA or release tag rather than tracking unreviewed floating branches.
- Retire or update skills whose target framework/API version is superseded (record rationale in PR description).
