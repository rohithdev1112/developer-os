#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
PROJECT_PATH="$REPO_ROOT"
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./automation/scripts/lint-all.sh [options]

Options:
  --path <dir>   Project directory to lint (default: repo root)
  --dry-run      Print planned lint commands without running them
  -h, --help     Show this help text
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --path)
      [[ $# -ge 2 ]] || { echo "Error: --path requires a value" >&2; exit 2; }
      PROJECT_PATH="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

[[ -d "$PROJECT_PATH" ]] || { echo "Error: project path not found: $PROJECT_PATH" >&2; exit 2; }
PROJECT_PATH="$(cd "$PROJECT_PATH" && pwd)"

find_tool() {
  local local_path="$1"
  local fallback="$2"
  if [[ -x "$local_path" ]]; then
    echo "$local_path"
  elif command -v "$fallback" >/dev/null 2>&1; then
    command -v "$fallback"
  else
    echo ""
  fi
}

RAN_COUNT=0
FAILURES=0

echo "Lint target: ${PROJECT_PATH}"
cd "$PROJECT_PATH"

# 1. ESLint
ESLINT_BIN="$(find_tool "${PROJECT_PATH}/node_modules/.bin/eslint" "eslint")"
HAS_ESLINT_CFG=0
for cfg in eslint.config.js eslint.config.mjs eslint.config.cjs .eslintrc.json .eslintrc.js .eslintrc.yml .eslintrc.yaml; do
  if [[ -f "$cfg" ]]; then HAS_ESLINT_CFG=1; break; fi
done
if [[ "$HAS_ESLINT_CFG" -eq 1 && -n "$ESLINT_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${ESLINT_BIN} ."
  else
    echo "==> Running ESLint..."
    if ! "$ESLINT_BIN" .; then
      echo "ESLint FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping ESLint (config or binary not found)."
fi

# 2. Biome
BIOME_BIN="$(find_tool "${PROJECT_PATH}/node_modules/.bin/biome" "biome")"
if [[ ( -f "biome.json" || -f "biome.jsonc" ) && -n "$BIOME_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${BIOME_BIN} lint ."
  else
    echo "==> Running Biome lint..."
    if ! "$BIOME_BIN" lint .; then
      echo "Biome lint FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping Biome lint (config or binary not found)."
fi

# 3. PHPStan
PHPSTAN_BIN="$(find_tool "${PROJECT_PATH}/vendor/bin/phpstan" "phpstan")"
if [[ ( -f "phpstan.neon" || -f "phpstan.neon.dist" ) && -n "$PHPSTAN_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${PHPSTAN_BIN} analyse --no-progress"
  else
    echo "==> Running PHPStan..."
    if ! "$PHPSTAN_BIN" analyse --no-progress; then
      echo "PHPStan FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping PHPStan (config or binary not found)."
fi

# 4. Repository validator
VALIDATOR=""
if [[ -f "${PROJECT_PATH}/scripts/validate-repo.mjs" ]]; then
  VALIDATOR="${PROJECT_PATH}/scripts/validate-repo.mjs"
fi
if [[ -n "$VALIDATOR" ]]; then
  if command -v node >/dev/null 2>&1; then
    RAN_COUNT=$((RAN_COUNT + 1))
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "[dry-run] Would run: node ${VALIDATOR} --root ${PROJECT_PATH}"
    else
      echo "==> Running scripts/validate-repo.mjs..."
      if ! node "$VALIDATOR" --root "$PROJECT_PATH"; then
        echo "validate-repo.mjs FAILED." >&2
        FAILURES=$((FAILURES + 1))
      fi
    fi
  else
    echo "Warning: node not found on PATH; skipping validate-repo.mjs." >&2
  fi
else
  echo "Skipping validate-repo.mjs (not present in target)."
fi

if [[ "$RAN_COUNT" -eq 0 ]]; then
  echo "No configured linters detected."
  exit 0
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Linting FAILED with ${FAILURES} failing check(s)." >&2
  exit 1
fi

echo "Linting PASSED."
