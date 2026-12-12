ARG NODE_VERSION=24.23.0
ARG ALPINE_VERSION=3.24
ARG PNPM_VERSION=12.25.1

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

# The frontend is deployed as a bundle, so the image contains no package.json
# of its packages and the SBOM scanner misses them. pnpm writes the frontend
# and its runtime dependencies, the workspace packages included, to a
# CycloneDX file, which the scanner reads from the image. The filter names the
# frontend, because pnpm lists the workspace packages only for a filtered
# project. pnpm 12 copies each package.json author, email included, into the
# file. strip-emails.jq removes the addresses and fails the build when one
# remains. The jq file comes from the named build context sbom-scripts, which
# points to .github/scripts/sbom, outside the frontend/ context.
USER root
RUN apk add --no-cache jq
USER node
COPY --from=sbom-scripts strip-emails.jq /tmp/strip-emails.jq
RUN pnpm --filter groupwriter-editor sbom --prod --sbom-format cyclonedx --sbom-type application \
  --out /tmp/groupwriter-frontend.cdx.json \
 && jq -f /tmp/strip-emails.jq /tmp/groupwriter-frontend.cdx.json \
  > /home/node/groupwriter-frontend.cdx.json

# Production:
FROM nginx/nginx-unprivileged:1.30.8-alpine-slim AS production

# zlib, OpenSSL and BusyBox are upgraded because the base image still contains
# the releases before their security fixes.
# The base image runs as the nginx user, and apk needs root.
USER root
RUN apk upgrade --no-cache zlib libssl3 libcrypto3 busybox busybox-binsh ssl_client
# Kubernetes verifies runAsNonRoot only against a numeric user. A user name
# makes the kubelet refuse to start the pod, because it cannot resolve the name
# without reading the image's /etc/passwd. 101:101 is the nginx user of the
# base image.
USER 101:101

COPY --from=production_builder --chown=nginx:nginx /home/node/app/dist /usr/share/nginx/html
COPY --from=production_builder /home/node/groupwriter-frontend.cdx.json /usr/share/groupwriter/
COPY --from=production_builder --chown=nginx:nginx /home/node/app/config/nginx/default.conf /etc/nginx/conf.d/default.conf
