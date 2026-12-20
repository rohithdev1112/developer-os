#!/usr/bin/env bash
set -euo pipefail

echo "==> Configuring Git defaults..."
git config --local commit.template .gitmessage || true
git config --local core.autocrlf false || true
git config --local pull.rebase true || true

if [[ -f pnpm-lock.yaml ]]; then
  echo "==> Installing dependencies from frozen pnpm lockfile..."
  pnpm install --frozen-lockfile --ignore-scripts
  echo "==> Preparing Husky hooks..."
  pnpm exec husky || true
elif [[ -f package.json ]]; then
  echo "==> No pnpm-lock.yaml detected; skipping dependency install."
  echo "    Run 'pnpm install' when ready to enable Prettier/ESLint/Husky/Commitlint."
fi

echo "==> Running repository validation..."
node ./scripts/validate-repo.mjs

echo "==> Dev Container ready."
