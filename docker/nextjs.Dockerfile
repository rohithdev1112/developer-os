# syntax=docker/dockerfile:1.7
# Enterprise Developer OS — Hardened Multi-Stage Next.js (App Router) Dockerfile
# Requires `output: "standalone"` in next.config.{js,mjs,ts}
# Production: pin base image tag to an immutable digest, e.g. node:22-alpine@sha256:<digest>

FROM node:22-alpine AS base
ENV NEXT_TELEMETRY_DISABLED=1 \
    PNPM_HOME="/pnpm" \
    PATH="/pnpm:${PATH}"
WORKDIR /app

# Stage 1: Install dependencies with frozen lockfile
FROM base AS deps
COPY package.json package-lock.json* pnpm-lock.yaml* ./
RUN if [ -f pnpm-lock.yaml ]; then \
      corepack enable && pnpm install --frozen-lockfile --ignore-scripts; \
    elif [ -f package-lock.json ]; then \
      npm ci --ignore-scripts; \
    else \
      echo "Missing lockfile (pnpm-lock.yaml or package-lock.json)" >&2 && exit 1; \
    fi

# Stage 2: Build standalone Next.js bundle
FROM base AS builder
# Only pass non-secret public build-time configuration via ARG
ARG NEXT_PUBLIC_APP_URL=""
ENV NEXT_PUBLIC_APP_URL="${NEXT_PUBLIC_APP_URL}" \
    NODE_ENV=production

COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN if [ -f pnpm-lock.yaml ]; then \
      corepack enable && pnpm run build; \
    else \
      npm run build; \
    fi

# Stage 3: Minimal non-root runner
FROM node:22-alpine AS runner
# hadolint ignore=DL3018
RUN apk add --no-cache tini \
  && addgroup --system --gid 1001 nodejs \
  && adduser --system --uid 1001 --ingroup nodejs nextjs

ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    HOSTNAME="0.0.0.0" \
    PORT=3000

WORKDIR /app

COPY --from=builder --chown=nextjs:nodejs /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

RUN mkdir -p /app/.next/cache && chown -R nextjs:nodejs /app/.next/cache

USER nextjs
EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD node -e "const port = process.env.PORT || 3000; fetch('http://127.0.0.1:' + port + '/api/health').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1));"

ENTRYPOINT ["/sbin/tini", "--"]
CMD ["node", "server.js"]
