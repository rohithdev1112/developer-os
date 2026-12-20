# Roo Code Quality Contract

Ground in `.ai/rules/coding.md`, `.ai/rules/typescript.md`, `.ai/rules/php.md`, and `.ai/standards/testing-standards.md`.

- Strict TypeScript (`strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, zero `any`, zero silent `catch {}`, zero floating promises).
- Strict PHP 8.3+ (`declare(strict_types=1);`, PER-CS 2.0, `readonly` DTOs, PHPStan max).
- Database: expand-contract zero-downtime migrations, explicit constraints, FK/tenant indexes, no `SELECT *`, canonical lock ordering.
- Frontend/UI: 4 explicit UI states, WCAG 2.2 AA, GPU-only motion (`transform`/`opacity`), `prefers-reduced-motion`.
- Mobile/3D: RN safe areas, `FlashList`, offline outbox; R3F disposal, DPR cap, zero `useFrame` allocations, WebGL fallback.
- Add targeted unit/integration/negative-auth tests for every behavior change or bug fix.
