#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_PATH="$(cd "${SCRIPT_DIR}/../.." && pwd)"
AUDIT_LEVEL="high"
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./automation/scripts/audit-deps.sh [options]

Options:
  --path <dir>      Project directory containing lockfiles (default: repo root)
  --level <level>   Minimum severity level: low|moderate|high|critical (default: high)
  --dry-run         Print planned audit commands without running them
  -h, --help        Show this help text
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --path)
      [[ $# -ge 2 ]] || { echo "Error: --path requires a value" >&2; exit 2; }
      PROJECT_PATH="$2"
      shift 2
      ;;
    --level)
      [[ $# -ge 2 ]] || { echo "Error: --level requires a value" >&2; exit 2; }
      AUDIT_LEVEL="$2"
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

case "$AUDIT_LEVEL" in
  low|moderate|high|critical) ;;
  *)
    echo "Error: --level must be one of: low, moderate, high, critical" >&2
    exit 2
    ;;
esac

[[ -d "$PROJECT_PATH" ]] || { echo "Error: project path not found: $PROJECT_PATH" >&2; exit 2; }
PROJECT_PATH="$(cd "$PROJECT_PATH" && pwd)"

DETECTED=0
FAILURES=0

echo "Dependency audit target: ${PROJECT_PATH} (level: ${AUDIT_LEVEL})"
cd "$PROJECT_PATH"

if [[ -f "pnpm-lock.yaml" ]]; then
  DETECTED=$((DETECTED + 1))
  if ! command -v pnpm >/dev/null 2>&1; then
    echo "Warning: pnpm-lock.yaml found, but pnpm is not installed; skipping." >&2
  elif [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: pnpm audit --audit-level=${AUDIT_LEVEL}"
  else
    echo "==> Auditing pnpm dependencies..."
    if ! pnpm audit "--audit-level=${AUDIT_LEVEL}"; then
      echo "pnpm audit FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping pnpm audit (pnpm-lock.yaml not found)."
fi

if [[ -f "package-lock.json" ]]; then
  DETECTED=$((DETECTED + 1))
  if ! command -v npm >/dev/null 2>&1; then
    echo "Warning: package-lock.json found, but npm is not installed; skipping." >&2
  elif [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: npm audit --audit-level=${AUDIT_LEVEL}"
  else
    echo "==> Auditing npm dependencies..."
    if ! npm audit "--audit-level=${AUDIT_LEVEL}"; then
      echo "npm audit FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping npm audit (package-lock.json not found)."
fi

if [[ -f "composer.lock" ]]; then
  DETECTED=$((DETECTED + 1))
  if ! command -v composer >/dev/null 2>&1; then
    echo "Warning: composer.lock found, but composer is not installed; skipping." >&2
  elif [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: composer audit --no-interaction"
  else
    echo "==> Auditing Composer dependencies..."
    if ! composer audit --no-interaction; then
      echo "composer audit FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  echo "Skipping Composer audit (composer.lock not found)."
fi

if [[ "$DETECTED" -eq 0 ]]; then
  echo "No supported lockfiles detected. Nothing to audit."
  exit 0
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Dependency audit FAILED with ${FAILURES} failing ecosystem(s)." >&2
  exit 1
fi

echo "Dependency audit PASSED."
