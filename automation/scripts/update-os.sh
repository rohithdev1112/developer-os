#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_PATH="$(cd "${SCRIPT_DIR}/../.." && pwd)"
REMOTE="origin"
BRANCH=""
DO_PULL=0
SKIP_VALIDATE=0
ALLOW_DIRTY=0
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: ./automation/scripts/update-os.sh [options]

Options:
  --repo <path>       Repository path (default: auto-detected repo root)
  --remote <name>     Git remote name (default: origin)
  --branch <name>     Git branch name (default: current branch)
  --pull              Pull updates using --ff-only
  --skip-validate     Skip running scripts/validate-repo.mjs
  --allow-dirty       Continue even if working tree has uncommitted changes
  --dry-run           Show planned actions without fetching, pulling, or validating
  -h, --help          Show this help text
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)
      [[ $# -ge 2 ]] || { echo "Error: --repo requires a value" >&2; exit 2; }
      REPO_PATH="$2"
      shift 2
      ;;
    --remote)
      [[ $# -ge 2 ]] || { echo "Error: --remote requires a value" >&2; exit 2; }
      REMOTE="$2"
      shift 2
      ;;
    --branch)
      [[ $# -ge 2 ]] || { echo "Error: --branch requires a value" >&2; exit 2; }
      BRANCH="$2"
      shift 2
      ;;
    --pull)
      DO_PULL=1
      shift
      ;;
    --skip-validate)
      SKIP_VALIDATE=1
      shift
      ;;
    --allow-dirty)
      ALLOW_DIRTY=1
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

command -v git >/dev/null 2>&1 || { echo "Error: git is required but not installed." >&2; exit 1; }
[[ -d "$REPO_PATH" ]] || { echo "Error: repository path not found: $REPO_PATH" >&2; exit 1; }
REPO_PATH="$(cd "$REPO_PATH" && pwd)"

if [[ "$(git -C "$REPO_PATH" rev-parse --is-inside-work-tree 2>/dev/null || echo false)" != "true" ]]; then
  echo "Error: not a git repository: $REPO_PATH" >&2
  exit 1
fi

if [[ -z "$BRANCH" ]]; then
  BRANCH="$(git -C "$REPO_PATH" rev-parse --abbrev-ref HEAD)"
fi

echo "Repository: $REPO_PATH"
echo "Branch:     $BRANCH (remote: $REMOTE)"

DIRTY_STATUS="$(git -C "$REPO_PATH" status --porcelain)"
if [[ -n "$DIRTY_STATUS" ]]; then
  if [[ "$ALLOW_DIRTY" -eq 1 ]]; then
    echo "Warning: working tree has uncommitted changes (--allow-dirty)." >&2
  else
    echo "Error: working tree is not clean. Commit or stash changes, or pass --allow-dirty." >&2
    exit 1
  fi
else
  echo "Working tree is clean."
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[dry-run] Would run: git -C \"$REPO_PATH\" fetch --prune \"$REMOTE\""
else
  git -C "$REPO_PATH" fetch --prune "$REMOTE"
fi

echo "--- Git Status ---"
git -C "$REPO_PATH" status --short --branch

UPSTREAM_REF="${REMOTE}/${BRANCH}"
REMOTE_EXISTS=0
if git -C "$REPO_PATH" rev-parse --verify --quiet "$UPSTREAM_REF" >/dev/null 2>&1; then
  REMOTE_EXISTS=1
  COUNTS="$(git -C "$REPO_PATH" rev-list --left-right --count "HEAD...${UPSTREAM_REF}")"
  echo "Ahead/Behind (HEAD vs ${UPSTREAM_REF}): ${COUNTS}"
else
  echo "Warning: remote ref '${UPSTREAM_REF}' not found; skipping ahead/behind check." >&2
fi

if [[ "$DO_PULL" -eq 1 ]]; then
  if [[ "$REMOTE_EXISTS" -ne 1 ]]; then
    echo "Error: cannot pull because remote ref '${UPSTREAM_REF}' does not exist." >&2
    exit 1
  fi
  if [[ "$BRANCH" == "HEAD" ]]; then
    echo "Error: cannot pull in detached HEAD state." >&2
    exit 1
  fi
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] Would run: git -C \"$REPO_PATH\" pull --ff-only \"$REMOTE\" \"$BRANCH\""
  else
    git -C "$REPO_PATH" pull --ff-only "$REMOTE" "$BRANCH"
    echo "Fast-forward pull completed."
  fi
fi

if [[ "$SKIP_VALIDATE" -eq 0 ]]; then
  VALIDATOR="${REPO_PATH}/scripts/validate-repo.mjs"
  if [[ -f "$VALIDATOR" ]]; then
    if command -v node >/dev/null 2>&1; then
      if [[ "$DRY_RUN" -eq 1 ]]; then
        echo "[dry-run] Would run: node \"$VALIDATOR\""
      else
        echo "Running scripts/validate-repo.mjs..."
        node "$VALIDATOR"
      fi
    else
      echo "Warning: node not found on PATH; skipping scripts/validate-repo.mjs." >&2
    fi
  else
    echo "Warning: validator not found at $VALIDATOR; skipping validation." >&2
  fi
fi

echo "update-os completed."
