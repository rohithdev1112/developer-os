# Dev Container — Enterprise Developer OS

Reproducible, non-root development container matching CI tool versions (Node 22 LTS, pnpm 9, PHP CLI, Composer 2, PostgreSQL/MySQL clients, and Gitleaks).

## Files

| File | Purpose |
|---|---|
| `devcontainer.json` | Container features, port forwarding, VS Code extensions/settings, least-privilege `runArgs` (`--cap-drop=ALL`, `no-new-privileges`) |
| `Dockerfile` | Debian Bookworm slim base with Node 22, PHP CLI, Composer, Corepack/pnpm, DB clients, and pinned Gitleaks |
| `post-create.sh` | Local git template configuration, conditional frozen-lockfile install, Husky setup, and `validate-repo.mjs` check |

## Usage

1. Open the repository in VS Code with the **Dev Containers** extension (`ms-vscode-remote.remote-containers`).
2. Run **Dev Containers: Reopen in Container**.
3. Wait for `post-create.sh` to complete and verify `node ./scripts/validate-repo.mjs` exits `0`.

## Security Notes

- Runs as non-root `node` user with `--cap-drop=ALL` and `--security-opt=no-new-privileges:true`.
- Never bake secrets, SSH private keys, or `.env` files into the container image.
- Note: Debian Bookworm ships `php8.2-cli` in default apt repos; add Sury (`packages.sury.org`) if strict PHP 8.3/8.4 CLI parity is required in derived app containers, or use `docker/php-fpm.Dockerfile`.
