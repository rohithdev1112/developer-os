# Context Loader Template

> Compact per-stack context file chassis for `.ai/contexts/<stack>.md` (keep under ~100 lines to preserve AI context budget).

## Stack Fingerprint
- **Runtime / Framework:** `<VERSIONS>`
- **Data Store(s):** `<ENGINE + VERSION>`
- **Primary Folder Layout:** `<link to .ai/standards/folder-structures/<stack>.md>`

## Mandatory Reads (Load Only What Applies)
- Universal contract: `AGENTS.md`
- Hard rules: `.ai/rules/<stack>.md`, `.ai/rules/security.md`
- Forbidden patterns: `.ai/memory/forbidden-patterns.md`

## Stack-Specific Hard Invariants
- `<Invariant 1>`
- `<Invariant 2>`
- `<Invariant 3>`

## Canonical Commands
```text
install:   <cmd>
lint:      <cmd>
typecheck: <cmd>
test:      <cmd>
build:     <cmd>
```

## External Skill References (Do Not Copy)
- Resolve via `node ./.ai/skills/load-skill.mjs --tag <tag>`.
