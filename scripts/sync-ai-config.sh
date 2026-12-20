#!/usr/bin/env bash
set -euo pipefail

# Enterprise Developer OS — AI Config Sync (Bash)
# Copies universal AI contracts and the selected stack context into an existing repo.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TARGET_PATH=""
STACK="nextjs"
INCLUDE_BASELINE=false
FORCE=false
DRY_RUN=false

usage() {
  cat <<'EOF'
Usage: ./scripts/sync-ai-config.sh --target <path> [options]

Options:
  --target <path>      Target repository directory (required)
  --stack <name>       Stack context: enterprise-saas|mern|mern-api|nextjs|php|laravel|react-native|three-d
  --include-baseline   Also sync .editorconfig, .gitleaks.toml, memory, and OWASP baselines
  --force              Overwrite existing destination files
  --dry-run            Show actions without writing files
  --help, -h           Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)
      TARGET_PATH="${2:-}"
      shift 2
      ;;
    --stack)
      STACK="${2:-}"
      shift 2
      ;;
    --include-baseline)
      INCLUDE_BASELINE=true
      shift
      ;;
    --force)
      FORCE=true
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      printf 'Error: unknown option "%s"\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ -z "$TARGET_PATH" ]]; then
  printf 'Error: --target is required.\n' >&2
  usage >&2
  exit 1
fi

if [[ ! -d "$TARGET_PATH" ]]; then
  printf 'Error: target directory does not exist: %s\n' "$TARGET_PATH" >&2
  exit 1
fi

RESOLVED_TARGET="$(cd "$TARGET_PATH" && pwd)"

case "$STACK" in
  enterprise-saas|saas) CONTEXT_FILE="enterprise-saas.md" ;;
  mern|mern-api)        CONTEXT_FILE="mern.md" ;;
  nextjs)               CONTEXT_FILE="nextjs.md" ;;
  php|laravel)          CONTEXT_FILE="php.md" ;;
  react-native|rn)      CONTEXT_FILE="react-native.md" ;;
  three-d|3d)           CONTEXT_FILE="three-d.md" ;;
  *)
    printf 'Error: unsupported stack "%s".\n' "$STACK" >&2
    exit 1
    ;;
esac

FILES_TO_SYNC=(
  "AGENTS.md"
  "CLAUDE.md"
  "GEMINI.md"
  "COPILOT.md"
  ".github/copilot-instructions.md"
  ".ai/contexts/${CONTEXT_FILE}"
)

if [[ "$INCLUDE_BASELINE" == "true" ]]; then
  FILES_TO_SYNC+=(
    ".editorconfig"
    ".gitleaks.toml"
    ".ai/memory/forbidden-patterns.md"
    ".ai/memory/project-standards.md"
    ".ai/security/owasp-top10.md"
    ".ai/security/owasp-api-top10.md"
  )
fi

printf '=== Enterprise Developer OS — AI Config Sync ===\n'
printf 'Source: %s\n' "$REPO_ROOT"
printf 'Target: %s\n' "$RESOLVED_TARGET"
printf 'Stack:  %s (.ai/contexts/%s)\n\n' "$STACK" "$CONTEXT_FILE"

copied=0
skipped=0
missing=0

for rel in "${FILES_TO_SYNC[@]}"; do
  src="${REPO_ROOT}/${rel}"
  dst="${RESOLVED_TARGET}/${rel}"

  if [[ ! -f "$src" ]]; then
    printf '  [warn] missing source file: %s\n' "$rel" >&2
    missing=$((missing + 1))
    continue
  fi

  if [[ -f "$dst" && "$FORCE" != "true" ]]; then
    printf '  [skip] %s (already exists; pass --force to overwrite)\n' "$rel"
    skipped=$((skipped + 1))
    continue
  fi

  if [[ "$DRY_RUN" == "true" ]]; then
    printf '  [dry-run] would copy %s\n' "$rel"
    copied=$((copied + 1))
    continue
  fi

  mkdir -p "$(dirname "$dst")"
  cp -- "$src" "$dst"
  printf '  [copy] %s\n' "$rel"
  copied=$((copied + 1))
done

printf '\nSync summary: copied=%d skipped=%d missing=%d\n' "$copied" "$skipped" "$missing"
