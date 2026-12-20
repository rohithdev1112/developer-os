.PHONY: help validate validate-links validate-json format format-check lint secrets bootstrap

help:
	@echo "Enterprise Developer OS Commands:"
	@echo "  make validate        Run full repository validation"
	@echo "  make validate-links  Verify internal markdown links"
	@echo "  make validate-json   Validate all JSON configuration files"
	@echo "  make format          Format files with Prettier"
	@echo "  make format-check    Check formatting without modifying files"
	@echo "  make lint            Run ESLint checks"
	@echo "  make secrets         Scan repository with Gitleaks"

validate:
	node ./scripts/validate-repo.mjs

validate-links:
	node ./scripts/validate-repo.mjs --links

validate-json:
	node ./scripts/validate-repo.mjs --json

format:
	npx prettier --write "**/*.{json,md,yml,yaml,js,mjs,ts}"

format-check:
	npx prettier --check "**/*.{json,md,yml,yaml,js,mjs,ts}"

lint:
	npx eslint .

secrets:
	gitleaks detect --config .gitleaks.toml --verbose
