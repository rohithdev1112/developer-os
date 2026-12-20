#!/usr/bin/env bash
set -euo pipefail

# Enterprise Developer OS — New Project Bootstrap (Bash)
# Scaffolds a clean, security-first project directory from Developer OS baselines.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

STACK=""
TARGET_PATH=""
PROJECT_NAME=""
INIT_GIT=false
FORCE=false
DRY_RUN=false

usage() {
  cat <<'EOF'
Usage: ./scripts/new-project.sh --stack <name> --target <path> [options]

Options:
  --stack <name>    enterprise-saas|saas|mern|mern-api|nextjs|php|laravel|react-native|rn|three-d|3d
  --target <path>   Destination directory for the new project (required)
  --name <name>     Project name (defaults to target folder name)
  --init-git        Initialize a Git repository on branch main
  --force           Allow writing into a non-empty directory / overwriting files
  --dry-run         Preview actions without creating files
  --help, -h        Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --stack)    STACK="${2:-}"; shift 2 ;;
    --target)   TARGET_PATH="${2:-}"; shift 2 ;;
    --name)     PROJECT_NAME="${2:-}"; shift 2 ;;
    --init-git) INIT_GIT=true; shift ;;
    --force)    FORCE=true; shift ;;
    --dry-run)  DRY_RUN=true; shift ;;
    --help|-h)  usage; exit 0 ;;
    *)
      printf 'Error: unknown option "%s"\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ -z "$STACK" || -z "$TARGET_PATH" ]]; then
  printf 'Error: both --stack and --target are required.\n' >&2
  usage >&2
  exit 1
fi

case "$STACK" in
  enterprise-saas|saas) CANONICAL="enterprise-saas" ;;
  mern|mern-api)        CANONICAL="mern" ;;
  nextjs)               CANONICAL="nextjs" ;;
  php|laravel)          CANONICAL="php" ;;
  react-native|rn)      CANONICAL="react-native" ;;
  three-d|3d)           CANONICAL="three-d" ;;
  *)
    printf 'Error: unsupported stack "%s".\n' "$STACK" >&2
    exit 1
    ;;
esac

if [[ -z "$PROJECT_NAME" ]]; then
  PROJECT_NAME="$(basename "$TARGET_PATH")"
fi

if [[ ! "$PROJECT_NAME" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
  printf 'Error: project name "%s" contains unsupported characters.\n' "$PROJECT_NAME" >&2
  exit 1
fi

if [[ -d "$TARGET_PATH" ]]; then
  if [[ -n "$(ls -A "$TARGET_PATH" 2>/dev/null || true)" && "$FORCE" != "true" ]]; then
    printf 'Error: target directory is not empty: %s (pass --force to continue)\n' "$TARGET_PATH" >&2
    exit 1
  fi
fi

case "$CANONICAL" in
  php)
    DIRS=(app/Domain app/Application app/Infrastructure app/Http config database/migrations routes tests/Unit tests/Feature docs architecture/adr)
    ;;
  react-native)
    DIRS=(src/app src/features src/components src/services src/hooks src/theme src/types tests docs architecture/adr)
    ;;
  three-d)
    DIRS=(src/scenes src/components src/shaders src/hooks src/lib public/models tests docs architecture/adr)
    ;;
  nextjs)
    DIRS=(src/app src/features src/components src/lib src/server src/types tests/unit tests/e2e docs architecture/adr)
    ;;
  *)
    DIRS=(src/domain src/application src/infrastructure src/interfaces src/shared tests/unit tests/integration docs architecture/adr)
    ;;
esac

COPY_PAIRS=(
  ".editorconfig:.editorconfig"
  ".gitignore:.gitignore"
  ".gitattributes:.gitattributes"
  ".gitleaks.toml:.gitleaks.toml"
  "templates/.vscode/settings.json:.vscode/settings.json"
  "templates/.vscode/extensions.json:.vscode/extensions.json"
  "templates/.vscode/tasks.json:.vscode/tasks.json"
  ".github/dependabot.yml:.github/dependabot.yml"
  ".github/PULL_REQUEST_TEMPLATE.md:.github/PULL_REQUEST_TEMPLATE.md"
)

if [[ "$CANONICAL" != "php" ]]; then
  COPY_PAIRS+=(
    ".nvmrc:.nvmrc"
    ".prettierrc:.prettierrc"
    ".prettierignore:.prettierignore"
    "tsconfig.base.json:tsconfig.base.json"
    "biome.json:biome.json"
  )
fi

case "$CANONICAL" in
  nextjs)
    COPY_PAIRS+=(
      "docker/nextjs.Dockerfile:Dockerfile"
      "docker/docker-compose.nextjs.yml:docker-compose.yml"
      "docker/dockerignore.node:.dockerignore"
      ".github/workflows/ci-nextjs.yml:.github/workflows/ci.yml"
    )
    ;;
  mern)
    COPY_PAIRS+=(
      "docker/node-api.Dockerfile:Dockerfile"
      "docker/docker-compose.mern.yml:docker-compose.yml"
      "docker/dockerignore.node:.dockerignore"
      ".github/workflows/ci-node.yml:.github/workflows/ci.yml"
    )
    ;;
  enterprise-saas)
    COPY_PAIRS+=(
      "docker/nextjs.Dockerfile:Dockerfile"
      "docker/docker-compose.postgres.yml:docker-compose.yml"
      "docker/dockerignore.node:.dockerignore"
      ".github/workflows/ci-nextjs.yml:.github/workflows/ci.yml"
    )
    ;;
  php)
    COPY_PAIRS+=(
      "docker/php-fpm.Dockerfile:Dockerfile"
      "docker/docker-compose.php.yml:docker-compose.yml"
      "docker/nginx.conf:docker/nginx.conf"
      "docker/dockerignore.php:.dockerignore"
      ".github/workflows/ci-php.yml:.github/workflows/ci.yml"
    )
    ;;
  react-native)
    COPY_PAIRS+=(".github/workflows/ci-react-native.yml:.github/workflows/ci.yml")
    ;;
  three-d)
    COPY_PAIRS+=(".github/workflows/ci-nextjs.yml:.github/workflows/ci.yml")
    ;;
esac

printf '=== Enterprise Developer OS — New Project Bootstrap ===\n'
printf 'Project: %s\n' "$PROJECT_NAME"
printf 'Stack:   %s (baseline: %s)\n' "$STACK" "$CANONICAL"
printf 'Target:  %s\n\n' "$TARGET_PATH"

if [[ "$DRY_RUN" == "true" ]]; then
  printf '[dry-run] Would create directories: %s\n' "${DIRS[*]}"
else
  mkdir -p -- "$TARGET_PATH"
  for dir in "${DIRS[@]}"; do
    mkdir -p -- "${TARGET_PATH}/${dir}"
  done
fi

copied=0
for entry in "${COPY_PAIRS[@]}"; do
  src_rel="${entry%%:*}"
  dst_rel="${entry#*:}"
  src="${REPO_ROOT}/${src_rel}"
  dst="${TARGET_PATH}/${dst_rel}"

  if [[ ! -f "$src" ]]; then
    printf '  [warn] missing template file: %s\n' "$src_rel" >&2
    continue
  fi
  if [[ -f "$dst" && "$FORCE" != "true" ]]; then
    continue
  fi
  if [[ "$DRY_RUN" == "true" ]]; then
    printf '  [dry-run] copy %s -> %s\n' "$src_rel" "$dst_rel"
  else
    mkdir -p -- "$(dirname "$dst")"
    cp -- "$src" "$dst"
    copied=$((copied + 1))
  fi
done

if [[ "$DRY_RUN" == "true" ]]; then
  printf '  [dry-run] would run sync-ai-config.sh --target %s --stack %s --include-baseline\n' "$TARGET_PATH" "$CANONICAL"
else
  SYNC_ARGS=(--target "$TARGET_PATH" --stack "$CANONICAL" --include-baseline)
  if [[ "$FORCE" == "true" ]]; then
    SYNC_ARGS+=(--force)
  fi
  bash "${SCRIPT_DIR}/sync-ai-config.sh" "${SYNC_ARGS[@]}"
fi

README_PATH="${TARGET_PATH}/README.md"
if [[ "$DRY_RUN" == "true" ]]; then
  printf '  [dry-run] would write starter README.md\n'
elif [[ ! -f "$README_PATH" || "$FORCE" == "true" ]]; then
  cat >"$README_PATH" <<EOF
# ${PROJECT_NAME}

Bootstrapped from **Enterprise Developer OS** using the \`${CANONICAL}\` stack baseline.

## Engineering Baseline

- **AI Contract:** [AGENTS.md](./AGENTS.md)
- **Stack Context:** [.ai/contexts/${CANONICAL}.md](./.ai/contexts/${CANONICAL}.md)
- **Forbidden Patterns:** [.ai/memory/forbidden-patterns.md](./.ai/memory/forbidden-patterns.md)
- **Security Baseline:** [.ai/security/owasp-top10.md](./.ai/security/owasp-top10.md)
- **Secret Scanning:** \`.gitleaks.toml\`

## Next Steps

1. Review and customize \`.github/workflows/ci.yml\` and \`docker-compose.yml\` (if present).
2. Create an environment example file (\`.env.example\`) with placeholder values only.
3. Enable branch protection, Dependabot, and secret scanning on your Git remote.
4. Record architectural choices as ADRs under \`architecture/adr/\`.
EOF
fi

if [[ "$INIT_GIT" == "true" ]]; then
  if ! command -v git >/dev/null 2>&1; then
    printf 'Warning: git not found; skipping repository initialization.\n' >&2
  elif [[ "$DRY_RUN" == "true" ]]; then
    printf '  [dry-run] would run git init -b main in %s\n' "$TARGET_PATH"
  else
    git -C "$TARGET_PATH" init -b main >/dev/null 2>&1 || git -C "$TARGET_PATH" init >/dev/null
  fi
fi

printf '\nProject "%s" scaffolded (%d template files copied) at: %s\n' "$PROJECT_NAME" "$copied" "$TARGET_PATH"
