#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_PATH="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CHECK_MODE=0
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./automation/scripts/format-all.sh [options]

Options:
  --path <dir>   Project directory to format (default: repo root)
  --check        Check formatting without modifying files
  --dry-run      Print planned formatter commands without running them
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
    --check)
      CHECK_MODE=1
      shift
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

MODE_LABEL="write"
[[ "$CHECK_MODE" -eq 1 ]] && MODE_LABEL="check"
echo "Format target: ${PROJECT_PATH} (mode: ${MODE_LABEL})"
cd "$PROJECT_PATH"

# 1. Prettier
PRETTIER_BIN="$(find_tool "${PROJECT_PATH}/node_modules/.bin/prettier" "prettier")"
HAS_PRETTIER_CFG=0
for cfg in .prettierrc .prettierrc.json .prettierrc.yml .prettierrc.yaml .prettierrc.js .prettierrc.cjs .prettierrc.mjs prettier.config.js prettier.config.mjs; do
  if [[ -f "$cfg" ]]; then HAS_PRETTIER_CFG=1; break; fi
done
if [[ "$HAS_PRETTIER_CFG" -eq 1 && -n "$PRETTIER_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  MODE_FLAG="--write"
  [[ "$CHECK_MODE" -eq 1 ]] && MODE_FLAG="--check"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${PRETTIER_BIN} ${MODE_FLAG} '**/*.{json,md,yml,yaml,js,mjs,ts,tsx,jsx,css}'"
  else
    echo "==> Running Prettier..."
    if ! "$PRETTIER_BIN" "$MODE_FLAG" "**/*.{json,md,yml,yaml,js,mjs,ts,tsx,jsx,css}"; then
      echo "Prettier FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping Prettier (config or binary not found)."
fi

# 2. Biome
BIOME_BIN="$(find_tool "${PROJECT_PATH}/node_modules/.bin/biome" "biome")"
if [[ ( -f "biome.json" || -f "biome.jsonc" ) && -n "$BIOME_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  biome_args=(format .)
  [[ "$CHECK_MODE" -eq 0 ]] && biome_args+=(--write)
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${BIOME_BIN} ${biome_args[*]}"
  else
    echo "==> Running Biome format..."
    if ! "$BIOME_BIN" "${biome_args[@]}"; then
      echo "Biome format FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping Biome format (config or binary not found)."
fi

# 3. Laravel Pint (PHP)
PINT_BIN="$(find_tool "${PROJECT_PATH}/vendor/bin/pint" "pint")"
if [[ -f "composer.json" && -n "$PINT_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  pint_args=()
  [[ "$CHECK_MODE" -eq 1 ]] && pint_args+=(--test)
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${PINT_BIN} ${pint_args[*]}"
  else
    echo "==> Running Laravel Pint..."
    if ! "$PINT_BIN" "${pint_args[@]}"; then
      echo "Pint FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping Laravel Pint (composer.json or pint binary not found)."
fi

if [[ "$RAN_COUNT" -eq 0 ]]; then
  echo "No configured formatters detected."
  exit 0
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Formatting FAILED with ${FAILURES} failing tool(s)." >&2
  exit 1
fi

echo "Formatting PASSED."
