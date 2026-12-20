#!/usr/bin/env bash
set -euo pipefail

# Enterprise Developer OS — Workstation Bootstrap (Bash)
# Checks installed toolchains, optionally configures Git conventions and
# installs dependencies, then runs repository integrity validation.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIGURE_GIT=false
INSTALL_DEPS=false
SKIP_VALIDATION=false

usage() {
  cat <<'EOF'
Usage: ./scripts/bootstrap-dev.sh [options]

Options:
  --configure-git     Set local git core.autocrlf=false, core.eol=lf, pull.rebase=true
  --install-deps      Install JS devDependencies via pnpm
  --skip-validation   Skip running scripts/validate-repo.mjs
  --help, -h          Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --configure-git)
      CONFIGURE_GIT=true
      shift
      ;;
    --install-deps)
      INSTALL_DEPS=true
      shift
      ;;
    --skip-validation)
      SKIP_VALIDATION=true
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

missing_required=0

check_tool() {
  local name="$1"
  local version_arg="$2"
  local required="$3"

  if ! command -v "$name" >/dev/null 2>&1; then
    if [[ "$required" == "true" ]]; then
      printf '  [ ] %-12s MISSING (required)\n' "$name"
      missing_required=$((missing_required + 1))
    else
      printf '  [ ] %-12s not found (optional)\n' "$name"
    fi
    return 0
  fi

  local ver
  ver="$("$name" "$version_arg" 2>&1 | head -n 1 || true)"
  printf '  [x] %-12s %s\n' "$name" "$ver"
}

printf '=== Enterprise Developer OS — Workstation Bootstrap ===\n'
printf 'Repository: %s\n\n' "$REPO_ROOT"
printf 'Checking installed toolchains:\n'

check_tool git --version true
check_tool node -v true
check_tool pnpm -v false
check_tool npm -v false
check_tool php -v false
check_tool composer --version false
check_tool docker --version false
check_tool gitleaks version false
check_tool code --version false
check_tool gh --version false

if command -v node >/dev/null 2>&1; then
  node_major="$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo '0')"
  if [[ "$node_major" -lt 22 ]]; then
    printf '\nWarning: Detected Node.js v%s. package.json recommends Node.js >= 22.0.0 (see .nvmrc).\n' "$node_major" >&2
  fi
fi

if [[ "$CONFIGURE_GIT" == "true" ]]; then
  if command -v git >/dev/null 2>&1; then
    printf '\nApplying local Git conventions...\n'
    git -C "$REPO_ROOT" config --local core.autocrlf false
    git -C "$REPO_ROOT" config --local core.eol lf
    git -C "$REPO_ROOT" config --local pull.rebase true
    printf '  Configured core.autocrlf=false, core.eol=lf, pull.rebase=true\n'
  else
    printf '\nWarning: git not found; skipping --configure-git.\n' >&2
  fi
fi

if [[ "$INSTALL_DEPS" == "true" ]]; then
  if command -v pnpm >/dev/null 2>&1 && [[ -f "${REPO_ROOT}/package.json" ]]; then
    printf '\nInstalling dependencies with pnpm...\n'
    if [[ -f "${REPO_ROOT}/pnpm-lock.yaml" ]]; then
      pnpm --dir "$REPO_ROOT" install --frozen-lockfile
    else
      pnpm --dir "$REPO_ROOT" install
    fi
  else
    printf '\nWarning: pnpm or package.json not available; skipping --install-deps.\n' >&2
  fi
fi

if [[ "$SKIP_VALIDATION" == "false" ]]; then
  printf '\n'
  if command -v node >/dev/null 2>&1 && [[ -f "${SCRIPT_DIR}/validate-repo.mjs" ]]; then
    node "${SCRIPT_DIR}/validate-repo.mjs" --root "$REPO_ROOT"
  else
    printf 'Warning: node or validate-repo.mjs unavailable; skipping validation.\n' >&2
  fi
fi

if [[ "$missing_required" -gt 0 ]]; then
  printf '\nBootstrap incomplete: %d required tool(s) missing.\n' "$missing_required" >&2
  exit 1
fi

printf '\nWorkstation bootstrap check completed.\n'
