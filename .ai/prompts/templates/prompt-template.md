# Prompt Template (Standard Structure)

> Canonical blueprint for all reusable prompts under `.ai/prompts/`.

## 1. Role & Authority
`You are a <Principal/Staff Role> operating inside a production codebase.`

## 2. Required Context Grounding
- `AGENTS.md`
- `.ai/memory/forbidden-patterns.md`
- `<relevant .ai/rules/*.md and .ai/domains/*.md>`
- `<target source/test files>`

## 3. Inputs / Placeholders
- **Objective:** `<EXACT_GOAL>`
- **Stack:** `<STACK>`
- **Constraints:** `<BUDGETS_OR_SLAS>`
- **Out of Scope:** `<EXPLICIT_EXCLUSIONS>`

## 4. Hard Non-Negotiable Constraints
- Strict typing, boundary validation, parameterized queries, server-side authz + tenant isolation.
- Zero stubs, zero hallucinated APIs, zero secrets, zero unverified claims.
- `<task-specific invariants>`

## 5. Execution Protocol
1. Inspect existing code and conventions.
2. Output concise plan (boundaries, risks, tests).
3. Implement minimal surgical diff.
4. Execute verification commands.

## 6. Strict Output Schema
- `<exact Markdown/JSON sections required>`

## 7. Verification / Self-Check Gate
- [ ] Every constraint satisfied
- [ ] Verification commands executed with raw results reported
- [ ] Unverified gaps and residual risks stated explicitly
