# VS Code Workspace Configuration

Production-grade VS Code setup for **Enterprise Developer OS**, pre-configured for TypeScript, React/Next.js, Node/Express, PHP 8.3+/Laravel, React Native (Expo & CLI), PostgreSQL/MySQL/MongoDB, Docker, and AI-assisted workflows.

---

## Included Files

| File | Purpose | Auto-Loaded by VS Code? |
|---|---|---|
| [settings.json](./settings.json) | Strict formatting, ESLint/Biome save actions, TS/PHP/Tailwind/Copilot/security defaults | Yes (workspace) |
| [extensions.json](./extensions.json) | Curated recommended & unwanted extensions across the full stack | Yes (prompts) |
| [launch.json](./launch.json) | Debug profiles: Node/TS, Next.js (server/client), PHP Xdebug, React Native/Hermes | Yes (Run & Debug) |
| [tasks.json](./tasks.json) | Repo validation, lint, typecheck, test, build, Gitleaks, PHPStan, Docker tasks | Yes (Tasks) |
| [mcp.json](./mcp.json) | Native VS Code MCP server definitions with interactive `${input:...}` secret prompts | Yes (MCP) |
| [snippets.code-snippets](./snippets.code-snippets) | Production TS / React / Next.js / Express / Zod / Vitest snippets | Yes (workspace) |
| [php.code-snippets](./php.code-snippets) | PHP 8.3+ strict DTOs, enums, PDO repositories, Laravel & PHPUnit snippets | Yes (workspace) |
| [react-native.code-snippets](./react-native.code-snippets) | React Native / Expo safe-area screens, FlashList, SecureStore, a11y snippets | Yes (workspace) |
| [keybindings.json](./keybindings.json) | Portable senior developer keybinding profile template | Manual import* |

> \* **Note on `keybindings.json`:** VS Code only loads keybindings from the **user** profile (`%APPDATA%\Code\User\keybindings.json` on Windows, `~/Library/Application Support/Code/User/keybindings.json` on macOS, `~/.config/Code/User/keybindings.json` on Linux). Copy or merge `.vscode/keybindings.json` via `scripts/setup-vscode.ps1` or **Preferences: Open Keyboard Shortcuts (JSON)**.

---

## Setup & Bootstrap

### Automated Profile Setup (Recommended)
```powershell
pwsh -File ./scripts/setup-vscode.ps1
```

### Recommended Multi-Root Workspace
Open [developer-os.code-workspace](../developer-os.code-workspace) for clean folder grouping across `.ai/`, `architecture/`, `templates/`, `docker/`, `mcp/`, and `checklists/`.

---

## Debugging Prerequisites

- **Node / TypeScript:** Ensure `tsx` or compiled `dist/` source maps (`"sourceMap": true`) are enabled.
- **Next.js:** Start `pnpm dev` via the `Next.js: Debug Full Stack` compound profile or `Next.js: Server (Node)`.
- **PHP Xdebug:** Configure `xdebug.mode=debug`, `xdebug.start_with_request=trigger`, and `xdebug.client_port=9003` in `php.ini` (Docker profile maps `/var/www/html` → `${workspaceFolder}`).
- **React Native (Hermes):** Install the `msjsdiag.vscode-react-native` or `expo.vscode-expo-tools` extension and ensure Metro is running on port `8081`.

---

## MCP Security Notice

All servers in [.vscode/mcp.json](./mcp.json) use `${input:...}` secret prompts with `"password": true` and enforce read-only defaults. Review [mcp/security-policy.md](../mcp/security-policy.md) before enabling any server. Never paste production writer credentials into VS Code prompts.

---

## Strict JSON Policy

Every `.json` and `.code-snippets` file in this directory is strictly valid JSON (no comments, no trailing commas) so `node ./scripts/validate-repo.mjs` parses them cleanly.
