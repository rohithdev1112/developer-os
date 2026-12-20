#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_PATH="$(cd "${SCRIPT_DIR}/../.." && pwd)"
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./automation/scripts/build-all.sh [options]

Options:
  --path <dir>   Project directory to build/check (default: repo root)
  --dry-run      Print planned build commands without running them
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

echo "Build check target: ${PROJECT_PATH}"
cd "$PROJECT_PATH"

# 1. Node / Next.js build script from package.json
if [[ -f "package.json" ]] && command -v node >/dev/null 2>&1; then
  HAS_BUILD="$(node -e "const fs=require('fs');const p=JSON.parse(fs.readFileSync('package.json','utf8'));console.log(p&&p.scripts&&typeof p.scripts.build==='string'?'1':'0');")"
  if [[ "$HAS_BUILD" == "1" ]]; then
    PM="npm"
    [[ -f "pnpm-lock.yaml" ]] && PM="pnpm"
    if command -v "$PM" >/dev/null 2>&1; then
      RAN_COUNT=$((RAN_COUNT + 1))
      if [[ "$DRY_RUN" -eq 1 ]]; then
        echo "[dry-run] Would run: ${PM} run build"
      else
        echo "==> Running ${PM} run build..."
        if ! "$PM" run build; then
          echo "${PM} build FAILED." >&2
          FAILURES=$((FAILURES + 1))
        fi
      fi
    else
      echo "Warning: build script found, but ${PM} is not installed; skipping." >&2
    fi
  else
    echo "Skipping Node build (no \"build\" script in package.json)."
  fi
fi

# 2. TypeScript typecheck
TSC_BIN="$(find_tool "${PROJECT_PATH}/node_modules/.bin/tsc" "tsc")"
if [[ -f "tsconfig.json" && -n "$TSC_BIN" ]]; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: ${TSC_BIN} --noEmit -p tsconfig.json"
  else
    echo "==> Running TypeScript check (tsc --noEmit)..."
    if ! "$TSC_BIN" --noEmit -p tsconfig.json; then
      echo "TypeScript check FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping TypeScript check (tsconfig.json or tsc binary not found)."
fi

# 3. Composer validation (PHP)
if [[ -f "composer.json" ]] && command -v composer >/dev/null 2>&1; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: composer validate --no-check-publish --no-interaction"
  else
    echo "==> Running Composer manifest validation..."
    if ! composer validate --no-check-publish --no-interaction; then
      echo "Composer validate FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping Composer validation (composer.json or composer not found)."
fi

# 4. Docker Compose config validation
FOUND_COMPOSE=""
for cf in docker-compose.yml docker-compose.yaml compose.yml compose.yaml; do
  if [[ -f "$cf" ]]; then FOUND_COMPOSE="$cf"; break; fi
done
if [[ -n "$FOUND_COMPOSE" ]] && command -v docker >/dev/null 2>&1; then
  RAN_COUNT=$((RAN_COUNT + 1))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: docker compose -f ${FOUND_COMPOSE} config -q"
  else
    echo "==> Validating Docker Compose config (${FOUND_COMPOSE})..."
    if ! docker compose -f "$FOUND_COMPOSE" config -q; then
      echo "Docker Compose config check FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping Docker Compose config check (compose file or docker not found)."
fi

if [[ "$RAN_COUNT" -eq 0 ]]; then
  echo "No build or config checks detected."
  exit 0
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Build checks FAILED with ${FAILURES} failing step(s)." >&2
  exit 1
fi

echo "All detected build checks PASSED."
