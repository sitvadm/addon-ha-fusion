# ha base image
ARG BUILD_FROM="ghcr.io/home-assistant/aarch64-base:latest"

# Build the architecture-independent web bundle natively. Building it in the
# target architecture under QEMU can stall or crash as the bundle grows.
FROM --platform=$BUILDPLATFORM node:22 AS builder
WORKDIR /app

# ha builder passes BUILD_VERSION from config.yaml
ARG BUILD_VERSION

ENV GIT_HOST="github.com"
ENV REPO_OWNER="minhtq00"
ENV REPO_NAME="ha-fusion"

### remote
# clone, build and remove repo example data
# --legacy-peer-deps: the app is built with pnpm; some deps (e.g.
# svelte-tiny-virtual-list) still declare a Svelte 4 peer, which npm rejects
RUN git clone --depth 1 --branch main "https://${GIT_HOST}/${REPO_OWNER}/${REPO_NAME}.git" . && \
  npm install --legacy-peer-deps --verbose && \
  npm run build && \
  npm prune --omit=dev --legacy-peer-deps && \
  rm -rf ./data/*

# second stage
ARG BUILD_FROM="ghcr.io/home-assistant/aarch64-base:latest"
FROM $BUILD_FROM
WORKDIR /rootfs

# copy files to /rootfs
COPY --from=builder /app/build ./build
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/server.js .
COPY --from=builder /app/package.json .

# copy run
COPY run.sh /

# install node, symlink persistent data and chmod run
RUN apk add --no-cache nodejs-current && \
  ln -s /rootfs/data /data && \
  chmod a+x /run.sh

# set environment
ENV PORT=8099 \
  NODE_ENV=production \
  ADDON=true

CMD [ "/run.sh" ]
