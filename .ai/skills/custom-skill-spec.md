# Custom Skill Specification (`SKILL.md` Contract)

> **Purpose:** Standard specification for authoring durable, reusable custom skills inside `developer-os` or project repositories.

---

## 1. Directory Layout

```text
skills/<kebab-case-skill-name>/
├── SKILL.md           # Required: YAML frontmatter + lean executable instructions
├── references/        # Optional: deep domain docs loaded on demand (avoid bloating SKILL.md)
├── scripts/           # Optional: deterministic helper scripts (audited, zero hardcoded secrets)
└── templates/         # Optional: starter templates referenced by path
```

---

## 2. Required `SKILL.md` Frontmatter

```yaml
---
name: invoice-ledger-audit
description: Audits billing, invoicing, and double-entry ledger code for minor-unit precision, idempotency, immutability, tax rounding, and tenant isolation. Use when creating or reviewing payment, invoice, refund, or accounting modules.
---
```

### Frontmatter Rules (`MUST`)
- `name`: lowercase `kebab-case`, concise (`<= 64` chars), unique across loaded skills.
- `description`: third-person, action-oriented, states **what** it does AND **when** to trigger it (`<= 1024` chars). Avoid vague descriptions ("Helps with backend stuff").

---

## 3. Body Structure (`<= 500` lines)

1. **Purpose & Scope:** Exact problem solved + out-of-scope boundaries.
2. **Preconditions / Inputs:** Files, schemas, or commands required before starting.
3. **Step-by-Step Procedure:** Crisp imperative steps with clear branch decisions.
4. **Hard Constraints (DO / DON'T):** Security, correctness, and architecture invariants (link to `.ai/rules/*` instead of duplicating entire rulebooks).
5. **Verification Gate:** Exact empirical commands and acceptance criteria.
6. **Progressive Disclosure Links:** Relative paths to `references/` for deep specs.

---

## 4. Security Constraints for Custom Skills (`MUST NOT`)
- Never embed API keys, tokens, internal prod URLs, or real customer PII in `SKILL.md`, `references/`, or `templates/`.
- Never include scripts that modify global user system configs, bypass git hooks, disable TLS/sandboxing, or execute arbitrary untrusted remote code.
- Always pin versions/flags explicitly when referencing CLI tools.
