# Developer Tooling Catalog

Curated, battle-tested tooling stack for daily senior/principal full-stack engineering across **TypeScript/Node.js, React/Next.js, PHP 8.3+/Laravel, React Native (Expo & CLI), PostgreSQL, MySQL, MongoDB, Redis, Docker, and Three.js/WebGL**.

---

## Catalog Index

| Document | Scope |
|---|---|
| [cli-stack.md](./cli-stack.md) | Shell, Git, runtime managers, package managers, HTTP/API CLIs, container tools |
| [linters-formatters.md](./linters-formatters.md) | ESLint, Biome, Prettier, TypeScript strictness, PHPStan/Psalm, Pint/PHP-CS-Fixer, Markdown/YAML |
| [security-scanners.md](./security-scanners.md) | Secret scanning (Gitleaks), SAST (Semgrep), SCA (OSV/pnpm/Composer), container/IaC (Trivy), DAST |
| [profiling-debugging.md](./profiling-debugging.md) | Node/V8 inspector, Clinic.js, React DevTools, Lighthouse/Web Vitals, Xdebug/SPX, Hermes, WebGL/Spector.js |
| [db-clients.md](./db-clients.md) | PostgreSQL, MySQL, MongoDB, Redis GUI & CLI clients, migration tools, and `EXPLAIN ANALYZE` workflows |

---

## Tooling Selection Principles

1. **Deterministic & CI-identical.** Every linter, formatter, typechecker, and security scanner run locally must run with the exact same version and config in CI.
2. **Fast feedback loops.** Prefer fast Rust/Go-backed CLIs (`ripgrep`, `fd`, `jq`, `biome`, `gitleaks`, `trivy`) for daily inner-loop ergonomics.
3. **Least-privilege defaults.** Never connect local GUI DB clients to production primary writers with superuser credentials.
4. **Minimal duplication.** Pick one formatter per language (e.g., Biome OR ESLint+Prettier; Pint OR PHP-CS-Fixer) per repository and lock it in `.editorconfig` and CI.

---

## Related Repository Files

- Editor setup: [.vscode/README.md](../.vscode/README.md) & [.vscode/extensions.json](../.vscode/extensions.json)
- AI & MCP integrations: [mcp/README.md](../mcp/README.md)
- Secret scanning rules: [.gitleaks.toml](../.gitleaks.toml)
- Formatting baseline: [.editorconfig](../.editorconfig)
