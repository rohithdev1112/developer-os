# Enterprise Developer OS — .dockerignore template for PHP 8.3+ / Laravel
# Copy to project root as `.dockerignore`

# Version control & CI
.git
.gitignore
.gitattributes
.github

# Secrets & local environment (NEVER bake into images)
.env
.env.*
!.env.example
*.pem
*.key
*.p12
*.pfx
secrets/
credentials.json
service-account*.json

# Composer vendor & JS artifacts (installed inside build stages)
vendor
node_modules
npm-debug.log*
pnpm-debug.log*

# Runtime caches, logs & generated state
storage/logs/*
storage/framework/cache/data/*
storage/framework/sessions/*
storage/framework/views/*
bootstrap/cache/*.php
.phpunit.result.cache
coverage

# Tests, static analysis caches & docs
tests
phpstan*.neon
psalm*.xml
phpunit.xml*
docs
*.md
!README.md

# Local tooling, editors & OS metadata
.vscode
.idea
.DS_Store
Thumbs.db
desktop.ini
*.log
tmp
temp
docker-compose*.yml
Dockerfile*
*.Dockerfile
