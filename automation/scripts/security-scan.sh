#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
TARGET_PATH="$REPO_ROOT"
STAGED=0
FAIL_ON_MISSING=0
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./automation/scripts/security-scan.sh [options]

Options:
  --path <dir>                Target directory to scan (default: repo root)
  --staged                    Scan staged changes only (gitleaks)
  --fail-on-missing-scanner   Exit 1 if gitleaks, semgrep, or trivy is missing
  --dry-run                   Print planned scanner commands without running them
  -h, --help                  Show this help text
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --path)
      [[ $# -ge 2 ]] || { echo "Error: --path requires a value" >&2; exit 2; }
      TARGET_PATH="$2"
      shift 2
      ;;
    --staged)
      STAGED=1
      shift
      ;;
    --fail-on-missing-scanner)
      FAIL_ON_MISSING=1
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

[[ -d "$TARGET_PATH" ]] || { echo "Error: target path not found: $TARGET_PATH" >&2; exit 2; }
TARGET_PATH="$(cd "$TARGET_PATH" && pwd)"

FAILURES=0
MISSING=()
RAN_EXTERNAL=0
HAS_GITLEAKS=0

echo "Security scan target: ${TARGET_PATH}"

if command -v gitleaks >/dev/null 2>&1; then
  HAS_GITLEAKS=1
  RAN_EXTERNAL=1
  gl_args=()
  if [[ "$STAGED" -eq 1 ]]; then
    gl_args+=(protect --staged --source "$TARGET_PATH" --redact --no-banner)
  else
    gl_args+=(detect --source "$TARGET_PATH" --redact --no-banner)
  fi
  if [[ -f "${TARGET_PATH}/.gitleaks.toml" ]]; then
    gl_args+=(--config "${TARGET_PATH}/.gitleaks.toml")
  fi
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: gitleaks ${gl_args[*]}"
  else
    echo "==> Running gitleaks..."
    if ! gitleaks "${gl_args[@]}"; then
      echo "gitleaks FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  MISSING+=(gitleaks)
  echo "Warning: gitleaks not installed; will run fallback check." >&2
fi

if command -v semgrep >/dev/null 2>&1; then
  RAN_EXTERNAL=1
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: semgrep scan --config auto --error --quiet ${TARGET_PATH}"
  else
    echo "==> Running semgrep..."
    if ! semgrep scan --config auto --error --quiet "$TARGET_PATH"; then
      echo "semgrep FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  MISSING+=(semgrep)
  echo "Warning: semgrep not installed; skipping SAST scan." >&2
fi

if command -v trivy >/dev/null 2>&1; then
  RAN_EXTERNAL=1
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: trivy fs --severity HIGH,CRITICAL --exit-code 1 --no-progress ${TARGET_PATH}"
  else
    echo "==> Running trivy..."
    if ! trivy fs --severity HIGH,CRITICAL --exit-code 1 --no-progress "$TARGET_PATH"; then
      echo "trivy FAILED." >&2
      FAILURES=$((FAILURES + 1))
    fi
  fi
else
  MISSING+=(trivy)
  echo "Warning: trivy not installed; skipping filesystem vulnerability scan." >&2
fi

if [[ "$HAS_GITLEAKS" -eq 0 ]]; then
  VALIDATOR="${REPO_ROOT}/scripts/validate-repo.mjs"
  if [[ -f "$VALIDATOR" ]] && command -v node >/dev/null 2>&1; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "[dry-run] Would run fallback: node ${VALIDATOR} --root ${TARGET_PATH}"
    else
      echo "==> Running fallback scripts/validate-repo.mjs..."
      if ! node "$VALIDATOR" --root "$TARGET_PATH"; then
        FAILURES=$((FAILURES + 1))
      fi
    fi
  else
    echo "Warning: fallback validator not available." >&2
  fi
fi

if [[ "$FAIL_ON_MISSING" -eq 1 && ${#MISSING[@]} -gt 0 ]]; then
  echo "Error: missing required scanner(s): ${MISSING[*]}" >&2
  exit 1
fi

if [[ "$FAILURES" -gt 0 ]]; then
  echo "Security scan FAILED with ${FAILURES} failing check(s)." >&2
  exit 1
fi

if [[ "$RAN_EXTERNAL" -eq 0 ]]; then
  echo "Security scan PASSED via fallback validator (install gitleaks/semgrep/trivy for full coverage)."
else
  echo "Security scan PASSED."
fi
