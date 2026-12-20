# Incident Memory Template

> Distill production incidents into durable guardrails so AI agents never reintroduce the same failure class. Never include customer PII, secrets, or raw dumps.

## Incident Summary
- **ID / Date:** `<INC-YYYY-NNN / YYYY-MM-DD>`
- **Severity:** `<SEV1 | SEV2 | SEV3 | SEV4>`
- **Affected Surface:** `<service / module / endpoint / tenant scope>`
- **Duration:** `<minutes/hours>`

## Root Cause (Technical)
- `<exact defect mechanism — e.g., missing composite index causing lock wait cascade>`

## Permanent Guardrail Added
- **Code/DB Fix:** `<PR / migration / constraint>`
- **Regression Test:** `<test file + assertion>`
- **AI Rule / Checklist Updated:** `<.ai/rules/*.md or checklists/*.md>`

## Forbidden Regression Pattern
- `<explicit rule future agents MUST obey>`
