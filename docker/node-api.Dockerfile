# syntax=docker/dockerfile:1.7
# Enterprise Developer OS — Hardened Multi-Stage Node.js / Express API Dockerfile
# Production: pin base image tag to an immutable digest, e.g. node:22-alpine@sha256:<digest>

FROM node:22-alpine AS base
ENV NODE_ENV=production \
    PNPM_HOME="/pnpm" \
    PATH="/pnpm:${PATH}"
WORKDIR /app

# Stage 1: Install all dependencies (including devDependencies for build)
FROM base AS deps
COPY package.json package-lock.json* pnpm-lock.yaml* ./
RUN if [ -f pnpm-lock.yaml ]; then \
      corepack enable && pnpm install --frozen-lockfile --ignore-scripts; \
    elif [ -f package-lock.json ]; then \
      npm ci --ignore-scripts; \
    else \
      echo "Missing lockfile (pnpm-lock.yaml or package-lock.json)" >&2 && exit 1; \
    fi

# Stage 2: Compile TypeScript / build application
FROM base AS build
ENV NODE_ENV=development
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN if [ -f pnpm-lock.yaml ]; then \
      corepack enable && pnpm run build; \
    else \
      npm run build; \
    fi

# Stage 3: Install production-only dependencies
FROM base AS prod-deps
COPY package.json package-lock.json* pnpm-lock.yaml* ./
RUN if [ -f pnpm-lock.yaml ]; then \
      corepack enable && pnpm install --prod --frozen-lockfile --ignore-scripts; \
    elif [ -f package-lock.json ]; then \
      npm ci --omit=dev --ignore-scripts && npm cache clean --force; \
    else \
      echo "Missing lockfile (pnpm-lock.yaml or package-lock.json)" >&2 && exit 1; \
    fi

# Stage 4: Minimal hardened runtime image
FROM node:22-alpine AS runtime
# hadolint ignore=DL3018
RUN apk add --no-cache tini

ENV NODE_ENV=production \
    PORT=4000 \
    HOST=0.0.0.0

WORKDIR /app

# Copy production dependencies and compiled artifacts owned by non-root `node` (UID 1000)
COPY --from=prod-deps --chown=node:node /app/node_modules ./node_modules
COPY --from=build --chown=node:node /app/dist ./dist
COPY --from=build --chown=node:node /app/package.json ./package.json

USER node
EXPOSE 4000

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
  CMD node -e "const port = process.env.PORT || 4000; fetch('http://127.0.0.1:' + port + '/healthz').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1));"

ENTRYPOINT ["/sbin/tini", "--"]
CMD ["node", "dist/server.js"]
