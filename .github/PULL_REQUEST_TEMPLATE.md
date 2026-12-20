## Summary

<!-- Briefly describe what changed and why. -->

## Type of Change

- [ ] `feat` — New feature, blueprint, template, or workflow
- [ ] `fix` — Bug fix or broken configuration/link fix
- [ ] `security` — Security hardening, vulnerability fix, or policy tightening
- [ ] `docs` — Documentation update
- [ ] `ci` / `build` — CI/CD workflow or Docker change
- [ ] `refactor` / `perf` / `test` / `chore` — Internal improvement

## Linked Issues & ADRs

- Closes #
- ADR (required if changing default architecture or weakening a gate):

## Scope & Breaking Changes

- Affected paths / modules:
- Breaking change? [ ] No  [ ] Yes (describe migration steps below):

## Security & Correctness Checklist

- [ ] No secrets, tokens, keys, `.env` files, or credentials committed (`gitleaks` clean).
- [ ] All external inputs validated at trust boundaries (schema/DTO validation).
- [ ] Queries are parameterized; no dynamic SQL/NoSQL/shell string interpolation.
- [ ] Authorization (RBAC/ABAC), object ownership, and tenant isolation enforced server-side (if applicable).
- [ ] Financial/billing calculations use integer minor units or fixed-precision decimals; idempotency keys enforced (if applicable).
- [ ] Workflow changes use least-privilege `permissions:`, no `curl | bash`, and safe `env:` binding instead of inline expression interpolation.
- [ ] Docker changes use multi-stage non-root images, healthchecks, and `${VAR}` env injection.

## Stack-Specific Checks (check all that apply)

- [ ] **Database:** Reversible expand-contract migration, constraints, and indexes verified.
- [ ] **Frontend / UI:** Loading, empty, error, and success states handled; WCAG 2.2 AA & reduced motion respected.
- [ ] **React Native:** Safe areas, keyboard handling, secure token storage, and list virtualization checked.
- [ ] **3D / WebGL:** GPU resource disposal, DPR cap, and non-WebGL fallback verified.
- [ ] **Not applicable** (docs/governance-only change).

## Verification Evidence

<!-- Paste exact commands executed and concise results. -->

```text
Command:
Result:
```

## Documentation & Changelog

- [ ] Updated relevant `README.md` / docs if behavior or usage changed.
- [ ] Updated `CHANGELOG.md` for user-visible changes.
