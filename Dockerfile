# #flui-managed
# syntax=docker/dockerfile:1.6

ARG NODE_IMAGE=node:24.23.0-alpine@sha256:da569d43a16b0fb87cfd57abdbf55e8bf7175a19683ebca4328bbddb68061a4c

# ─── Stage 1: builder ──────────────────────────────────────────────────────
FROM ${NODE_IMAGE} AS builder
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY . .
RUN npm run build && npm prune --omit=dev

# ─── Stage 2: runner ───────────────────────────────────────────────────────
FROM ${NODE_IMAGE} AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV PORT=3000
ENV NODE_OPTIONS="--max-old-space-size=128 --max-semi-space-size=8"

# The app runs on node alone: npm, npx and corepack carry their own
# dependencies, and their vulnerabilities, into an image that never calls them.
RUN apk upgrade --no-cache \
 && rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
      /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack \
      /opt/yarn-* /usr/local/bin/yarn /usr/local/bin/yarnpkg \
 && addgroup --system --gid 1001 nodejs \
 && adduser --system --uid 1001 nest

COPY --from=builder --chown=nest:nodejs /app/dist ./dist
COPY --from=builder --chown=nest:nodejs /app/node_modules ./node_modules
COPY --from=builder --chown=nest:nodejs /app/package.json ./package.json
COPY --from=builder --chown=nest:nodejs /app/public ./public
COPY --from=builder --chown=nest:nodejs /app/sql ./sql

USER nest

EXPOSE 3000

CMD ["node", "--optimize-for-size", "dist/main.js"]
