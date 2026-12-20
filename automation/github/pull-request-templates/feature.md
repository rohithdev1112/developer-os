## Summary

<!-- Describe the feature, user outcome, and why it is needed. Link the tracking issue or ADR. -->

- **Issue / Ticket:** `#`
- **ADR / Spec:** `N/A`
- **Scope:** `feat(<scope>): <short description>`

## Changes Made

- 

## API / Schema / Contract Impact

- [ ] No breaking API, event, CLI, or database contract changes
- [ ] Backward-compatible changes documented and versioned (`/api/v1/...`)
- [ ] Feature flag configured for progressive rollout (or justify direct release below)

## UI / Accessibility / States (if applicable)

- [ ] Loading, empty, error, and success states handled explicitly
- [ ] Keyboard navigation, focus management, and WCAG 2.2 AA contrast verified
- [ ] Respects `prefers-reduced-motion`

## Security & Multi-Tenancy Checklist

- [ ] External inputs validated at system boundaries (Zod / FormRequest / DTO)
- [ ] Server-side authorization and tenant scope enforced on every read/mutation
- [ ] Parameterized queries only; no untrusted HTML/shell interpolation
- [ ] No secrets, tokens, or PII committed or logged

## Verification

<!-- Paste exact commands run and pass/fail summaries. -->

- [ ] Lint & format:
- [ ] Typecheck / static analysis:
- [ ] Unit & integration tests:
- [ ] Production build:

## Rollout & Rollback Plan

- **Rollout:** 
- **Rollback:** 
- **Observability / Alerts:** 

## Screenshots / Demo (if UI)

<!-- Attach before/after screenshots or short screen capture. -->
