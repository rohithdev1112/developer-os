# Automation Scripts

Production-grade PowerShell, Bash, and Node.js automation scripts for **Enterprise Developer OS**.

## Compatibility & Safety Standards

- **PowerShell (`.ps1`):** `Set-StrictMode -Version Latest`, `$ErrorActionPreference = 'Stop'`, `[CmdletBinding()]`, `-WhatIf` support on modifying commands, compatible with both **Windows PowerShell 5.1** and **PowerShell 7+**.
- **Bash (`.sh`):** `#!/usr/bin/env bash`, `set -euo pipefail`, LF line endings, safe quoting.
- **Node.js (`.mjs`):** Pure standard library (zero npm dependencies), compatible with Node.js 20+ and 22+.
- **Safe by default:** Destructive or overwriting operations require explicit `-Force` / `--force`, and `cut-release.ps1` never pushes unless `-Push` is passed.

---

## Script Catalog

| Script | Shell / Runtime | Purpose |
|---|---|---|
| [`validate-repo.mjs`](./validate-repo.mjs) | Node.js | Validates Markdown minimum byte sizes, JSON/workspace/snippets syntax, internal relative links, and secret patterns. Prints exact repo stats. |
| [`validate-repo.ps1`](./validate-repo.ps1) | PowerShell | Wrapper invoking `validate-repo.mjs` via Node.js with a native PowerShell fallback when Node is unavailable. |
| [`check-secrets.ps1`](./check-secrets.ps1) | PowerShell | Runs `gitleaks` against the repo or staged files using `.gitleaks.toml` (with regex fallback if `gitleaks` is not installed). |
| [`setup-vscode.ps1`](./setup-vscode.ps1) | PowerShell | Installs recommended extensions from `.vscode/extensions.json` and optionally installs workspace snippets. |
| [`bootstrap-dev.ps1`](./bootstrap-dev.ps1) | PowerShell | Audits local toolchains (`git`, `node`, `pnpm`, `php`, `composer`, `docker`, `gitleaks`, `code`, `gh`), optionally configures Git EOL/deps, and runs validation. |
| [`bootstrap-dev.sh`](./bootstrap-dev.sh) | Bash | macOS/Linux equivalent of `bootstrap-dev.ps1`. |
| [`new-project.ps1`](./new-project.ps1) | PowerShell | Scaffolds a new project for `nextjs`, `mern`, `enterprise-saas`, `php`, `react-native`, or `three-d` from repo baselines. |
| [`new-project.sh`](./new-project.sh) | Bash | macOS/Linux equivalent of `new-project.ps1`. |
| [`sync-ai-config.ps1`](./sync-ai-config.ps1) | PowerShell | Syncs AI contracts (`AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `COPILOT.md`, `.github/copilot-instructions.md`) and stack context into an existing repo. |
| [`sync-ai-config.sh`](./sync-ai-config.sh) | Bash | macOS/Linux equivalent of `sync-ai-config.ps1`. |
| [`generate-adr.ps1`](./generate-adr.ps1) | PowerShell | Generates the next sequentially numbered ADR (`0001-<slug>.md`) under `architecture/adr/`. |
| [`cut-release.ps1`](./cut-release.ps1) | PowerShell | Validates the repo, bumps `package.json`, promotes `CHANGELOG.md` `[Unreleased]`, commits, and tags `vX.Y.Z`. |

---

## Common Usage

### Validate Repository Integrity
```powershell
# Full validation (Node.js recommended)
node ./scripts/validate-repo.mjs

# PowerShell wrapper (auto-falls back if Node is absent)
pwsh -File ./scripts/validate-repo.ps1

# Targeted checks
node ./scripts/validate-repo.mjs --json
node ./scripts/validate-repo.mjs --links
node ./scripts/validate-repo.mjs --min-bytes 200
```

### Scan for Secrets
```powershell
# Full repository scan
./scripts/check-secrets.ps1

# Staged changes only (pre-commit)
./scripts/check-secrets.ps1 -Staged
```

### Bootstrap Workstation & VS Code
```powershell
# Windows PowerShell
./scripts/bootstrap-dev.ps1 -ConfigureGit
./scripts/setup-vscode.ps1 -InstallSnippets

# macOS / Linux
./scripts/bootstrap-dev.sh --configure-git
```

### Scaffold a New Project
```powershell
# PowerShell
./scripts/new-project.ps1 -Stack nextjs -TargetPath ../my-saas-app -Name my-saas-app -InitGit
./scripts/new-project.ps1 -Stack mern-api -TargetPath ../my-api -WhatIf

# Bash
./scripts/new-project.sh --stack php --target ../billing-api --name billing-api --init-git
./scripts/new-project.sh --stack mern-api --target ../my-api --dry-run
```

### Sync AI Contracts into an Existing Repo
```powershell
./scripts/sync-ai-config.ps1 -TargetPath ../existing-repo -Stack nextjs -IncludeBaseline
./scripts/sync-ai-config.sh --target ../existing-repo --stack php --include-baseline --dry-run
```

### Generate an ADR or Cut a Release
```powershell
./scripts/generate-adr.ps1 -Title "Use PostgreSQL Row-Level Security" -Status Proposed
./scripts/cut-release.ps1 -Version 1.1.0 -WhatIf
```

---

## Supported Stack Aliases

`new-project.*` and `sync-ai-config.*` accept canonical stack names and short aliases:

| Canonical Context (`.ai/contexts/`) | Accepted Aliases |
|---|---|
| `enterprise-saas` | `enterprise-saas`, `saas` |
| `mern` | `mern`, `mern-api` |
| `nextjs` | `nextjs` |
| `php` | `php`, `laravel` |
| `react-native` | `react-native`, `rn` |
| `three-d` | `three-d`, `3d` |
