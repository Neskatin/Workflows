# ============================================================
# Dockerfile: Angular SSR sample app
#
# The CI pipeline builds the Angular app first, then prepares this
# Docker build context:
#
#   docker-build/
#   |-- Dockerfile
#   |-- app/
#   |   |-- browser/
#   |   `-- server/
#   `-- <optional additional files>
#
# Build locally from the prepared context:
#   docker build -t sample-app .
#
# Run:
#   docker run --rm -p 4000:4000 sample-app
# ============================================================

FROM node:22-alpine

ENV NODE_ENV=production
ENV PORT=4000

WORKDIR /app

RUN addgroup -S angular && adduser -S angular -G angular

COPY app/server ./server
COPY app/browser ./browser

# Keep optional pipeline-provided files, such as config or test files,
# without retaining the prepared context's Docker metadata.
COPY . /tmp/docker-context
RUN cp -r /tmp/docker-context/. /app/ \
    && rm -rf /tmp/docker-context /app/Dockerfile /app/.dockerignore /app/app \
    && chown -R angular:angular /app

USER angular

EXPOSE 4000

CMD ["node", "server/server.mjs"]
