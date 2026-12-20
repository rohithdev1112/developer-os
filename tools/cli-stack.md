# CLI Stack (Cross-Platform Baseline)

Standard command-line tooling for fast, reproducible development on Windows (PowerShell 7+/WSL2), macOS, and Linux.

---

## 1. Shell, Navigation & File Utilities

| Tool | Purpose | Windows (`winget`) | macOS (`brew`) |
|---|---|---|---|
| **PowerShell 7 (`pwsh`)** | Cross-platform automation scripts | `Microsoft.PowerShell` | `powershell` |
| **ripgrep (`rg`)** | Fast code search (respects `.gitignore`) | `BurntSushi.ripgrep.MSVC` | `ripgrep` |
| **fd** | Fast `find` alternative | `sharkdp.fd` | `fd` |
| **jq** | JSON inspection & pipeline transforms | `jqlang.jq` | `jq` |
| **yq** | YAML/TOML processor | `MikeFarah.yq` | `yq` |
| **bat** | Syntax-highlighted file viewer | `sharkdp.bat` | `bat` |
| **fzf** | Interactive fuzzy finder | `junegunn.fzf` | `fzf` |
| **starship** | Minimal, Git/runtime-aware shell prompt | `Starship.Starship` | `starship` |

---

## 2. Version Control & GitHub

| Tool | Purpose | Notes |
|---|---|---|
| **Git** | Source control | Enable `core.autocrlf=false` (repos enforce LF via `.editorconfig`/`.gitattributes`) |
| **GitHub CLI (`gh`)** | PRs, issues, workflow runs, releases | Authenticate with scoped token or `gh auth login`; use `gh pr checks --watch` |
| **delta** | Readable side-by-side Git diffs | Optional pager for `git diff` and `git show` |
| **lazygit** | Keyboard-driven TUI for staging/rebasing | Useful for partial hunk staging & clean commit history |

### Recommended Baseline Git Config
```bash
git config --global init.defaultBranch main
git config --global pull.rebase true
git config --global fetch.prune true
git config --global rebase.autoStash true
git config --global diff.colorMoved default
```

---

## 3. Runtimes & Package Managers

| Stack | Runtime Manager | Recommended Package Manager |
|---|---|---|
| **Node.js / TypeScript** | `fnm` or `nvm` (pin via `.node-version` / `.nvmrc`) | `pnpm` (via Corepack) — strict lockfiles, zero phantom deps |
| **PHP 8.3+** | Herd / Docker / `shivammathur/setup-php` | `composer` (`--prefer-dist`, commit `composer.lock`) |
| **React Native / Expo** | Node LTS + JDK 17 + Android SDK / Xcode | `pnpm` or `yarn` + `eas-cli` + `maestro` |
| **Python (tooling/scripts)** | `uv` or `pyenv` | `uv` (fast deterministic lockfiles) |

---

## 4. API & Network Diagnostics

| Tool | Purpose | Best Practice |
|---|---|---|
| **curl** | Raw HTTP/TLS debugging | Always quote URLs; use `-i` for headers, `--fail-with-body` in scripts |
| **HTTPie (`http`) / Bruno / REST Client** | Repeatable API testing | Store `.http` collections without real secrets (`{{env}}` vars) |
| **mkcert** | Locally trusted HTTPS dev certs | Never disable TLS verification (`NODE_TLS_REJECT_UNAUTHORIZED=0`) |
| **websocat** | WebSocket debugging | Verify close codes & heartbeats under proxy timeouts |

---

## 5. Containers & Cloud

| Tool | Purpose | Security Rule |
|---|---|---|
| **Docker Engine / Desktop + Buildx** | Multi-stage builds & Compose dev stacks | Non-root `USER`, pinned base images, `.dockerignore` excluding `.env*` |
| **dive** | Inspect Docker image layers & bloat | Check no secrets leaked in intermediate build layers |
| **hadolint** | Dockerfile linting | Enforce in CI alongside Trivy image scans |
| **OpenTelemetry Collector CLI** | Local trace/metric inspection | Verify correlation IDs and PII redaction before staging |
