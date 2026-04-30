# syntax=docker/dockerfile:1.6
FROM node:20-alpine AS base
WORKDIR /app

# Install only what we need; no deps in this minimal app
COPY app/package.json ./
RUN npm install --omit=dev || true

COPY app/ ./

# Run as non-root
RUN addgroup -S app && adduser -S app -G app && chown -R app:app /app
USER app

ENV PORT=3000 APP_VERSION=1.0.0
EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://localhost:3000/healthz || exit 1

CMD ["node", "server.js"]
