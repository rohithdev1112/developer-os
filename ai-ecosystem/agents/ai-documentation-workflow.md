# AI Documentation Workflow (Grounded Sync & Drift Detection)

> **Authority:** Inherits [../../AGENTS.md](../../AGENTS.md) and [../../.ai/standards/documentation-standards.md](../../.ai/standards/documentation-standards.md).  
> **Scope:** Keeping repository documentation, specs, runbooks, ADRs, and indexes synchronized with actual code and disk state — zero hallucinated flags, zero broken links, zero duplicated prose.  
> **Companion Specs:** [./provider-abstraction.md](./provider-abstraction.md) · [./long-term-memory-strategy.md](./long-term-memory-strategy.md) · [./prompt-chaining-workflows.md](./prompt-chaining-workflows.md)

---

## 1. Source-of-Truth Hierarchy (`MUST`)

When documentation conflicts with code or configs, resolve claims strictly in this order:
1. **Executable code, DB schemas/migrations, CI workflows, lockfiles, and actual disk layout** (empirical truth).
2. **`Accepted` ADRs** (`architecture/adr/`) and canonical contracts (`AGENTS.md`, `.ai/security/`, `.ai/standards/`).
3. **API/OpenAPI specs & automated generated docs.**
4. **Prose guides, READMEs, tutorials, and comments** (derived — update these when out of sync; never silently bend code to match stale prose).

> **Zero-Hallucination Rule (`MUST`).** An AI agent MUST NOT document a CLI flag, env var, API endpoint, config key, file path, script name, or capability unless verified directly against the actual file on disk in the same session.

---

## 2. Four-Step Grounded Documentation Sync Loop

```mermaid
flowchart LR
    S["1. Diff & Source Scan"] --> D["2. Drift Detection & Claim Map"]
    D --> U["3. Minimal Doc Update (Cross-Link, Don't Duplicate)"]
    U --> V["4. Link + Secret + Repo Validation Gate"]
```

| Step | Concrete Agent Actions | Binary Gate |
|---|---|---|
| **1. Diff & Source Scan** | Inspect `git diff --stat`, added/renamed/deleted files, changed scripts, env vars (`.env.example`), CLI args, API routes, and ADRs. | Exact list of impacted docs identified |
| **2. Drift Detection** | Check every existing claim (paths, commands, tables, version numbers, links) in impacted docs against disk/source. Flag contradictions explicitly (`DRIFT`, `STALE`, `MISSING`, `DUPLICATE`). | Every claim maps 1:1 to a verified source or is marked `TBD` |
| **3. Minimal Doc Update** | Edit only impacted sections using existing canonical templates ([../../docs/templates/README.md](../../docs/templates/README.md)). Cross-link to canonical docs instead of copying rules. Strip any secrets/PII. | Zero duplicated prose; zero invented examples or placeholder URLs |
| **4. Validation Gate** | Run automated link check, secret scan ([../../scripts/check-secrets.ps1](../../scripts/check-secrets.ps1)), and repo validator ([../../scripts/validate-repo.mjs](../../scripts/validate-repo.mjs) / [../../scripts/validate-repo.ps1](../../scripts/validate-repo.ps1)). | Zero broken relative links; zero leaked secrets; exit code `0` |

---

## 3. Mandatory Drift Triggers & SLA

Update documentation in the **same PR** (zero deferred drift) whenever a change modifies:
- Public API endpoint, status code, error payload, or auth requirement.
- Environment variable, CLI script/flag, or CI/automation workflow.
- Database schema semantics, migration workflow, or operational runbook.
- Added/removed/renamed files referenced by any README, index, or rule table.
- Supported AI agent adapter, capability tier, or MCP policy entry.

---

## 4. Formatting & Link Hygiene Rules

1. **Relative Links Only for Intra-Repo Refs (`MUST`).** Use verified relative markdown paths (`./sibling.md`, `../../AGENTS.md`) — never machine-specific absolute paths (`C:\...`, `/Users/...`).
2. **Verify Target Existence Before Linking (`MUST`).** Never link to planned/uncreated files as if they exist. Mention unbuilt roadmap paths in plain backticks tagged `(planned)` or omit until created.
3. **No Speculative Marketing or Filler Prose (`MUST NOT`).** Follow the terse normative anatomy in [../../.ai/standards/base-contract.md](../../.ai/standards/base-contract.md) — tables, schemas, and Mermaid diagrams over repetitive paragraphs.
4. **Preserve Generated Files Boundary (`MUST`).** If a doc is auto-generated from OpenAPI/typedoc/scripts, update the source annotations and re-run the generator rather than hand-editing generated output.
5. **Redact Real Examples (`MUST`).** Use RFC-reserved placeholder domains (`example.com`) and synthetic IDs/tokens — never copy real tenant IDs, emails, keys, or URLs.

---

## 5. Verification Gate

- Every relative markdown link resolves on disk with **0 broken links**.
- Zero duplicated rules copied from `AGENTS.md`, `.ai/rules/`, or `.ai/security/`.
- [../../scripts/validate-repo.mjs](../../scripts/validate-repo.mjs) (and secret check when applicable) passes with exit code `0`.
- Every command, path, and option cited in updated docs was verified in the actual workspace.

---

## 6. Cross-References

- Documentation standards: [../../.ai/standards/documentation-standards.md](../../.ai/standards/documentation-standards.md)
- Document templates index: [../../docs/templates/README.md](../../docs/templates/README.md)
- Doc generator prompt: [../../.ai/prompts/doc-generator.md](../../.ai/prompts/doc-generator.md)
- Tech writer role spec: [../../.ai/agents/tech-writer.md](../../.ai/agents/tech-writer.md)
- Automated repo validation: [../../scripts/validate-repo.mjs](../../scripts/validate-repo.mjs) · [../../scripts/validate-repo.ps1](../../scripts/validate-repo.ps1)
