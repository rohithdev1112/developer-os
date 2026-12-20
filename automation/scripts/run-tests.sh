#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_PATH="$(cd "${SCRIPT_DIR}/../.." && pwd)"
INCLUDE_E2E=0
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./automation/scripts/run-tests.sh [options]

Options:
  --path <dir>     Project directory to test (default: repo root)
  --include-e2e    Also run Playwright and Maestro E2E suites when configured
  --dry-run        Print planned test commands without running them
  -h, --help       Show this help text
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --path)
      [[ $# -ge 2 ]] || { echo "Error: --path requires a value" >&2; exit 2; }
      PROJECT_PATH="$2"
      shift 2
      ;;
    --include-e2e)
      INCLUDE_E2E=1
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

echo "Test runner target: ${PROJECT_PATH}"
cd "$PROJECT_PATH"

# 1. Vitest
HAS_VITEST_CFG=0
for cfg in vitest.config.ts vitest.config.js vitest.config.mjs vitest.config.mts; do
  if [[ -f "$cfg" ]]; then HAS_VITEST_CFG=1; break; fi
done
VITEST_BIN="$(find_tool "${PROJECT_PATH}/node_modules/.bin/vitest" "vitest")"
if [[ "$HAS_VITEST_CFG" -eq 1 && -n "$VITEST_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${VITEST_BIN} run"
  else
    echo "==> Running Vitest..."
    if ! "$VITEST_BIN" run; then
      echo "Vitest FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping Vitest (config or binary not found)."
fi

# 2. Jest
HAS_JEST_CFG=0
for cfg in jest.config.ts jest.config.js jest.config.cjs jest.config.mjs jest.config.json; do
  if [[ -f "$cfg" ]]; then HAS_JEST_CFG=1; break; fi
done
JEST_BIN="$(find_tool "${PROJECT_PATH}/node_modules/.bin/jest" "jest")"
if [[ "$HAS_JEST_CFG" -eq 1 && -n "$JEST_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${JEST_BIN} --ci"
  else
    echo "==> Running Jest..."
    if ! "$JEST_BIN" --ci; then
      echo "Jest FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping Jest (config or binary not found)."
fi

# 3. Pest / PHPUnit
HAS_PHPUNIT_CFG=0
if [[ -f "phpunit.xml" || -f "phpunit.xml.dist" ]]; then HAS_PHPUNIT_CFG=1; fi
PEST_BIN="$(find_tool "${PROJECT_PATH}/vendor/bin/pest" "pest")"
PHPUNIT_BIN="$(find_tool "${PROJECT_PATH}/vendor/bin/phpunit" "phpunit")"
if [[ "$HAS_PHPUNIT_CFG" -eq 1 && -n "$PEST_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${PEST_BIN} --no-interaction"
  else
    echo "==> Running Pest..."
    if ! "$PEST_BIN" --no-interaction; then
      echo "Pest FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
elif [[ "$HAS_PHPUNIT_CFG" -eq 1 && -n "$PHPUNIT_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${PHPUNIT_BIN}"
  else
    echo "==> Running PHPUnit..."
    if ! "$PHPUNIT_BIN"; then
      echo "PHPUnit FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping Pest/PHPUnit (phpunit.xml or binary not found)."
fi

# 4. Playwright (E2E)
HAS_PW_CFG=0
for cfg in playwright.config.ts playwright.config.js playwright.config.mjs; do
  if [[ -f "$cfg" ]]; then HAS_PW_CFG=1; break; fi
done
PW_BIN="$(find_tool "${PROJECT_PATH}/node_modules/.bin/playwright" "playwright")"
if [[ "$HAS_PW_CFG" -eq 1 && "$INCLUDE_E2E" -eq 1 && -n "$PW_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${PW_BIN} test"
  else
    echo "==> Running Playwright..."
    if ! "$PW_BIN" test; then
      echo "Playwright FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
elif [[ "$HAS_PW_CFG" -eq 1 && "$INCLUDE_E2E" -eq 0 ]]; then
  echo "Skipping Playwright E2E (pass --include-e2e to enable)."
else
  echo "Skipping Playwright (config or binary not found)."
fi

# 5. Maestro (Mobile E2E)
if [[ -d ".maestro" && "$INCLUDE_E2E" -eq 1 ]] && command -v maestro >/dev/null 2>&1; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: maestro test .maestro"
  else
    echo "==> Running Maestro..."
    if ! maestro test .maestro; then
      echo "Maestro FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
elif [[ -d ".maestro" && "$INCLUDE_E2E" -eq 0 ]]; then
  echo "Skipping Maestro mobile E2E (pass --include-e2e to enable)."
else
  echo "Skipping Maestro (.maestro directory or binary not found)."
fi

if [[ "$RAN_COUNT" -eq 0 ]]; then
  echo "No test suites configured or installed (all skipped)."
  exit 0
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Tests FAILED with ${FAILURES} failing runner(s)." >&2
  exit 1
fi

echo "All detected test suites PASSED."
