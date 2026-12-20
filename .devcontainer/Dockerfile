# Enterprise Developer OS — Hardened Dev Container
# Base: Node.js 22 LTS (Debian Bookworm slim) + PHP 8.3 CLI + security/lint utilities

FROM node:22-bookworm-slim AS devcontainer

ARG GITLEAKS_VERSION=8.21.2
ARG TARGETARCH

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    jq \
    make \
    openssh-client \
    php8.2-cli \
    php8.2-mbstring \
    php8.2-xml \
    php8.2-curl \
    php8.2-zip \
    php8.2-intl \
    php8.2-bcmath \
    php8.2-pdo \
    php8.2-pgsql \
    php8.2-mysql \
    postgresql-client \
    default-mysql-client \
    unzip \
  && rm -rf /var/lib/apt/lists/*

# Install Composer from official verified installer image
COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer

# Enable pnpm via Corepack
RUN corepack enable && corepack prepare pnpm@9.15.4 --activate

# Install pinned Gitleaks release for local secret scanning
RUN ARCH="$(dpkg --print-architecture)" \
  && case "${ARCH}" in \
       amd64) GL_ARCH="x64" ;; \
       arm64) GL_ARCH="arm64" ;; \
       *) echo "Unsupported arch: ${ARCH}" && exit 1 ;; \
     esac \
  && curl -fsSL -o /tmp/gitleaks.tar.gz \
     "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_${GL_ARCH}.tar.gz" \
  && tar -xzf /tmp/gitleaks.tar.gz -C /usr/local/bin gitleaks \
  && rm -f /tmp/gitleaks.tar.gz \
  && chmod 755 /usr/local/bin/gitleaks

# Ensure non-root node user owns workspace mount point
RUN mkdir -p /workspace && chown -R node:node /workspace

USER node
WORKDIR /workspace

CMD ["sleep", "infinity"]
