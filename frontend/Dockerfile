ARG NODE_VERSION=24.22.3
ARG ALPINE_VERSION=3.24
ARG PNPM_VERSION=10.34.9

# Base:
FROM node:${NODE_VERSION}-alpine${ALPINE_VERSION} AS base

ENV APP_PATH=/home/node/app
WORKDIR $APP_PATH

RUN apk add --no-cache bash git \
 && corepack enable \
 && chown node:node $APP_PATH

USER node

ARG PNPM_VERSION
RUN corepack prepare pnpm@${PNPM_VERSION} --activate

# Workspace manifests + the local packages (their sources run a `prepare` build on install).
COPY --chown=node:node package.json pnpm-lock.yaml pnpm-workspace.yaml tsconfig.json ./
COPY --chown=node:node packages ./packages

# Development:
FROM base AS development
RUN pnpm install --frozen-lockfile

# Production builder:
FROM base AS production_builder
ARG VITE_HOCUSPOCUS_SERVER_URL
ARG VITE_HOCUSPOCUS_SUBDOMAIN
ARG VITE_LEGAL_URL
ARG VITE_PRIVACY_STATEMENT_URL

RUN pnpm install --frozen-lockfile

COPY --chown=node:node src ./src
COPY --chown=node:node public ./public
COPY --chown=node:node config ./config
COPY --chown=node:node postcss.config.mjs vite.config.ts index.html ./

RUN pnpm run build

# The frontend ships as a bundle, so its packages leave no package.json in the
# image and the SBOM scanner misses them. Keep only the package.json of the
# frontend and of each runtime dependency, the workspace packages included.
# The filter reads the `dependencies` of the JSON tree, because the dev
# dependencies must stay out. It also skips `typescript` and `@types/*`, which
# enter the tree only as optional peers. The frontend is the workspace root, so
# its own path has no trailing slash and the second sed expression maps it
# to `.`.
USER root
RUN apk add --no-cache jq
USER node
RUN set -o pipefail \
 && pnpm list --prod --depth Infinity --json \
  | jq -r 'def paths: .path, (.dependencies // {} | to_entries[] | select(.key != "typescript" and (.key | startswith("@types/") | not)) | .value | paths); .[] | paths' \
  | sed -e "s#^$APP_PATH/##" -e "s#^$APP_PATH\$#.#" -e 's#$#/package.json#' \
  | sort -u \
  | tar -cf - -T - \
  | (mkdir -p /home/node/frontend-manifests && tar -xf - -C /home/node/frontend-manifests)

# Production:
FROM nginx/nginx-unprivileged:1.30.7-alpine-slim AS production

# zlib is upgraded because the base image ships a release with CVE-2026-4738.
# The base image runs as the nginx user, and apk needs root.
USER root
RUN apk upgrade --no-cache zlib
USER nginx

COPY --from=production_builder --chown=nginx:nginx /home/node/app/dist /usr/share/nginx/html
COPY --from=production_builder /home/node/frontend-manifests/ /usr/share/groupwriter/frontend-manifests/
COPY --from=production_builder --chown=nginx:nginx /home/node/app/config/nginx/default.conf /etc/nginx/conf.d/default.conf
