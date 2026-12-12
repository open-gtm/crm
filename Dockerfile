# syntax=docker/dockerfile:1
FROM node:26.15.0-bookworm-slim@sha256:4a5807762790d6e489c993634938788d597859e636be4c5219f4f3690119ba2f AS build
WORKDIR /src
# Node 25 and later no longer bundle corepack, so install a pinned one; it then runs the pnpm
# version named in package.json.
RUN npm install --global --ignore-scripts corepack@0.36.0 && corepack enable
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml tsconfig.base.json ./
COPY packages/sdk/package.json packages/sdk/
COPY packages/server/package.json packages/server/
COPY packages/web/package.json packages/web/
RUN pnpm install --frozen-lockfile --ignore-scripts
COPY packages packages
RUN pnpm --filter @hl-crm-db/sdk build && pnpm --filter @hl-crm-db/server build \
 && pnpm --filter @hl-crm-db/server deploy --prod --legacy /out
# The web UI: static files the API serves from its own origin (WEB_UI=false turns that off). Kept apart
# from /out so the runtime image can make them root-owned and read-only to the user the server runs as.
RUN pnpm --filter @hl-crm-db/web build && cp -r packages/web/dist /web \
 && find /web -type d -exec chmod 0755 {} + && find /web -type f -exec chmod 0644 {} +

RUN mkdir -p /out/data/blobs

# Runtime: distroless (no shell, no package manager, no npm), running as a non-root user.
FROM gcr.io/distroless/nodejs26-debian13:nonroot@sha256:98f3e55809fbef854a14bbcfc7a83e70906ff818643b60ff1c997a1c9ff49ac9
LABEL org.opencontainers.image.title="hl-crm-db" \
      org.opencontainers.image.description="Open-source headless CRM backend: REST API, web UI, MCP servers and worker" \
      org.opencontainers.image.source="https://github.com/open-gtm/crm" \
      org.opencontainers.image.licenses="AGPL-3.0-only"
ENV NODE_ENV=production
WORKDIR /app
# The code and the web UI are root-owned and read-only to the server's user (the server reloads index.html
# when it changes, so the process must not be able to rewrite what it serves, nor swap the directory).
# Only the data directories belong to it.
COPY --from=build /out /app
COPY --from=build /web /app/web
COPY --from=build --chown=65532:65532 /out/data /app/data
COPY --from=build --chown=65532:65532 /out/data /data
# The AGPL licence travels with the distributed binaries.
COPY LICENSE /licenses/LICENSE
USER 65532
ENTRYPOINT ["/nodejs/bin/node", "dist/cli.js"]
CMD ["api"]
