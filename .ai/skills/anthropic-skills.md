# Anthropic Skills Integration Guide

> **Scope:** Guidelines for applying Anthropic-style structured skills (document generation, frontend design craft, MCP server engineering, skill authoring, and test/eval harnesses) inside `developer-os`.

---

## 1. High-Value Capabilities

| Capability | When to Activate | Output Standard |
|---|---|---|
| **Architecture & Spec Synthesis** | Complex features, ADRs, RFCs, API specs | Concise decision docs with contracts, failure modes, threat model, rollback plan |
| **Document Artifact Generation** | Invoices/reports PDFs, DOCX SOPs, XLSX models, PPTX decks | Verified layout, zero truncated/overflowing text, real calculations (formulas over hard-coded totals) |
| **MCP Server Building** | Connecting internal DBs, docs, GitHub, observability safely | Strict input schema validation, least-privilege scopes, read-only default, prompt-injection defense |
| **Frontend Design Craft** | Avoiding generic template aesthetics on flagship pages | Intentional typography, cohesive semantic tokens, clear hierarchy, full WCAG AA |
| **Skill Authoring & Eval** | Creating/updating project `SKILL.md` modules | Clear trigger description, lean progressive disclosure, deterministic scripts, verified test prompts |

---

## 2. Hard Integration Rules (`MUST`)

- **Do not execute untrusted bundled scripts blindly.** Inspect shell/Python/Node scripts before execution; never run downloaded binaries or curl-pipe-shell snippets.
- **MCP security compliance:** Every MCP server built using Anthropic MCP skills must follow [../../mcp/security-policy.md](../../mcp/security-policy.md) (or repo security baseline if customized): explicit schema bounds, parameterized queries, no unrestricted filesystem/shell tools, secret redaction in responses.
- **Document & export safety:** When generating PDFs/DOCX/XLSX from user data, sanitize HTML/template inputs (prevent SSRF via headless Chromium `file://` or internal metadata URLs) and neutralize CSV/Excel formula injection (`=`, `+`, `-`, `@` leading cell prefixes).
- **Real data verification:** Never fabricate financial totals, legal clauses, or compliance certifications in generated artifacts.

---

## 3. Quality Gate
- Outputs validated empirically (rendered page inspection for PDFs/UI, schema/unit tests for MCP tools, `validate-repo.mjs` for skill docs).
