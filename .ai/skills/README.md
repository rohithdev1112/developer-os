# AI Skills Integration Index

> **Purpose:** Governs how external and custom AI skill ecosystems integrate with `developer-os` without copying/vendoring external skills or bypassing [AGENTS.md](../../AGENTS.md) or [security.md](../rules/security.md).  
> **Architecture:** Reference external clones via **Index + Registry + Loader + Adapters** — zero duplicated third-party skill code inside this repository.

---

## Core Adapter Layer

| Component | File | Responsibility |
|---|---|---|
| **Registry** | [registry.json](./registry.json) | Machine-readable catalog of external sources, env vars, tags, fallback docs, required rules |
| **Schema** | [registry.schema.json](./registry.schema.json) | JSON Schema validating `registry.json` entries and security policies |
| **Index** | [index.md](./index.md) | Task / skill ID lookup table & env setup |
| **Loader Spec** | [loader.md](./loader.md) | Containment, pinning, precedence & fallback resolution protocol |
| **Loader CLI** | [load-skill.mjs](./load-skill.mjs) | Zero-dependency Node resolver with symlink/traversal protection |

---

## Supported External Skill Ecosystems

| Ecosystem | Adapter | Deep Guide |
|---|---|---|
| **Anthropic Skills** | [anthropic-adapter.md](./adapters/anthropic-adapter.md) | [anthropic-skills.md](./anthropic-skills.md) |
| **Emilkowalski Skills** | [emilkowalski-adapter.md](./adapters/emilkowalski-adapter.md) | [emilkowalski-skills.md](./emilkowalski-skills.md) |
| **CaldoAI Skills** | [caldoai-adapter.md](./adapters/caldoai-adapter.md) | [caldoai-skills.md](./caldoai-skills.md) |
| **UI UX Pro Max Skills** | [ui-ux-pro-max-adapter.md](./adapters/ui-ux-pro-max-adapter.md) | [ui-ux-pro-max-skills.md](./ui-ux-pro-max-skills.md) |

---

## Governance Documents

- **Task → Skill Selection:** [routing-matrix.md](./routing-matrix.md)
- **Authoring New Repo Skills:** [custom-skill-spec.md](./custom-skill-spec.md)
- **Evaluating & Auditing Skills:** [skill-verification.md](./skill-verification.md)

---

## Precedence Rule

```text
User explicit request (safe)
  > Repository security rules (.ai/rules/security.md, AGENTS.md)
    > Stack & domain rules (.ai/rules/*, .ai/domains/*)
      > External skill instructions (via adapter)
```
