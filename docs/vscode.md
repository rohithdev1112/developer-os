# VS Code Production Workspace Guide

Standardized VS Code setup for **Enterprise Developer OS** supporting TypeScript, React/Next.js, Node/Express, PHP 8.3+/Laravel, React Native, PostgreSQL/MySQL/MongoDB, Docker, and secure MCP integration.

> Exact configuration files are documented in [`.vscode/README.md`](../.vscode/README.md).

---

## 1. Automated Profile Bootstrap

Run the setup script from repository root:

```powershell
pwsh -File ./scripts/setup-vscode.ps1
```

Then open [`developer-os.code-workspace`](../developer-os.code-workspace) for clean multi-root grouping across `.ai/`, `architecture/`, `docs/`, `templates/`, `docker/`, `mcp/`, and `checklists/`.

---

## 2. Included Workspace Configuration

| File | What It Configures |
|---|---|
| [`.vscode/settings.json`](../.vscode/settings.json) | Format on save, ESLint/Biome save actions, strict TS IntelliSense, PHP/Tailwind defaults, secret/security exclusions |
| [`.vscode/extensions.json`](../.vscode/extensions.json) | Curated stack extensions + unwanted noisy/conflicting extension warnings |
| [`.vscode/launch.json`](../.vscode/launch.json) | Debug profiles for Node/TS, Next.js full stack (server + browser), PHP Xdebug (port `9003`), React Native Hermes |
| [`.vscode/tasks.json`](../.vscode/tasks.json) | One-click tasks for repo validation, link checks, lint, typecheck, format, Gitleaks, PHPStan, and Docker |
| [`.vscode/mcp.json`](../.vscode/mcp.json) | Native MCP server config using interactive `${input:...}` secret prompts (`"password": true`) |
| [`.vscode/snippets.code-snippets`](../.vscode/snippets.code-snippets) | Production TS / React / Next.js / Express / Zod / Vitest snippets |
| `.vscode/php.code-snippets` & `.vscode/react-native.code-snippets` | Strict PHP 8.3+ and React Native / Expo / FlashList / SecureStore snippets |
| `.vscode/keybindings.json` | Portable senior developer keybinding profile (imported into user profile manually or via `setup-vscode.ps1`) |

---

## 3. Debugging Quick Reference

- **Node.js / TypeScript:** Ensure `"sourceMap": true` in `tsconfig.json` (inherited from `tsconfig.base.json`). Use `tsx` watch or compiled `dist/` launch configs.
- **Next.js Full Stack:** Start the compound debug profile to attach both Node server breakpoints (RSC, Route Handlers, Server Actions) and browser breakpoints simultaneously.
- **PHP Xdebug:** Configure `xdebug.mode=debug`, `xdebug.start_with_request=trigger`, `xdebug.client_port=9003`, and path mappings (`/var/www/html` → `${workspaceFolder}`) for Docker PHP-FPM.
- **React Native (Hermes):** Install Expo Tools or React Native Tools extension with Metro listening on port `8081`.

---

## 4. Workspace Security Rules

1. **Workspace Trust:** Never accept Workspace Trust on untrusted cloned repositories before inspecting `.vscode/tasks.json`, `.vscode/settings.json`, and `package.json` scripts.
2. **MCP Secrets:** Keep read-only DB credentials only in interactive `${input:...}` prompts—never paste production writer passwords or commit secrets into `.vscode/mcp.json`. Read [`mcp/security-policy.md`](../mcp/security-policy.md).
3. **Strict JSON:** All `.json` and `.code-snippets` files inside `.vscode/` must remain strict valid JSON (no trailing commas or comments) so `node ./scripts/validate-repo.mjs --json` passes.
4. **Prevent Extension Sprawl:** Avoid installing unverified AI/formatting extensions with broad filesystem or network permissions.

---

## 5. Related References

- [Development Standards](./development-standards.md)
- [AI Workflow Guide](./ai-workflow-guide.md)
- [MCP Integration](../mcp/README.md)
