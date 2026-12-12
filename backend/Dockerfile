ARG NODE_VERSION=24.23.0
ARG ALPINE_VERSION=3.24
ARG PNPM_VERSION=12.25.1

FROM node:${NODE_VERSION}-alpine${ALPINE_VERSION} AS base

ENV APP_PATH=/home/node/app
WORKDIR $APP_PATH

RUN corepack enable \
 && chown node:node $APP_PATH

USER node

ARG PNPM_VERSION
RUN corepack prepare pnpm@${PNPM_VERSION} --activate


FROM base AS builder

# Default placeholder for Prisma schema validation (overridable via --build-arg)
ARG DATABASE_URL="postgresql://placeholder:placeholder@localhost:5432/placeholder"
ENV DATABASE_URL=${DATABASE_URL}

COPY --chown=node:node package.json pnpm-lock.yaml pnpm-workspace.yaml tsconfig.json tsconfig.prod.json prisma.config.ts ./
RUN pnpm install --frozen-lockfile

COPY --chown=node:node src/ ./src/
COPY --chown=node:node prisma/ ./prisma/
RUN pnpm exec prisma generate
RUN pnpm run build:prod


FROM base AS development


# The production dependencies are installed in a stage of their own, so the
# production image receives node_modules without the package manager that
# built it. The install downloads Prisma's schema engine, which
# `prisma migrate deploy` runs, so a container start needs no download.
FROM base AS prod-deps

COPY --chown=node:node package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile --prod


# The production image starts from plain Alpine and receives only what the
# container runs. The official Node.js image also carries npm and yarn, which
# nothing here calls, and scanners report their CVEs for every release.
FROM alpine:${ALPINE_VERSION} AS production

ENV APP_PATH=/home/node/app

# libstdc++ is the C++ runtime the node binary links against. The user and the
# group match the ones of the official Node.js image.
# The upgrade installs the patched zlib, OpenSSL and BusyBox packages, because
# the base image still contains the releases before the security fixes.
# Prisma's schema engine links against the OpenSSL libraries of the base image.
RUN apk upgrade --no-cache zlib libssl3 libcrypto3 busybox busybox-binsh ssl_client \
 && apk add --no-cache libstdc++ tini \
 && addgroup -g 1000 node \
 && adduser -u 1000 -G node -s /bin/sh -D node \
 && install -d -o node -g node $APP_PATH

# The binary the build stages ran, so NODE_VERSION sets the version once.
# The image contains no package manager: the entrypoint calls node directly.
COPY --from=base /usr/local/bin/node /usr/local/bin/node

# Kubernetes verifies runAsNonRoot only against a numeric user. A user name
# makes the kubelet refuse to start the pod, because it cannot resolve the name
# without reading the image's /etc/passwd. 1000:1000 is the node user above.
USER 1000:1000

ENV NODE_ENV=production
# The Prisma CLI asks a Prisma server for a newer release on each run and
# caches the answer in the home directory. A container start must not depend
# on that server, and the root file system can be read-only.
ENV CHECKPOINT_DISABLE=1
WORKDIR $APP_PATH

COPY --chown=node:node package.json ./
COPY --from=prod-deps --chown=node:node $APP_PATH/node_modules ./node_modules
COPY --from=builder --chown=node:node $APP_PATH/dist ./dist
COPY --from=builder --chown=node:node $APP_PATH/prisma ./dist/prisma
COPY --from=builder --chown=node:node $APP_PATH/prisma.config.ts ./dist/prisma.config.ts

COPY --chown=node:node --chmod=755 entrypoint.prod.sh ./

ENTRYPOINT ["/sbin/tini", "--"]
CMD ["./entrypoint.prod.sh"]
