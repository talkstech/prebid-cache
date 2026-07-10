# ── Build stage ───────────────────────────────────────────────────────────────
FROM golang:1.25-alpine AS build

RUN apk add --no-cache git

WORKDIR /app

COPY go.mod go.sum ./
RUN go mod download

COPY . .

RUN go build \
    -ldflags "-X github.com/prebid/prebid-cache/version.Ver=$(git describe --tags 2>/dev/null || echo dev) \
              -X github.com/prebid/prebid-cache/version.Rev=$(git rev-parse HEAD 2>/dev/null || echo unknown)" \
    -o prebid-cache .

# ── Runtime stage ─────────────────────────────────────────────────────────────
FROM alpine:3.20

ARG STAGE=stg

# redis-server + redis-cli for health checks; supervisor for process management
RUN apk add --no-cache redis supervisor

# prebid-cache binary
COPY --from=build /app/prebid-cache /usr/local/bin/prebid-cache
RUN chmod +x /usr/local/bin/prebid-cache

# Stage-specific config files
COPY deploy/${STAGE}/config.yaml /etc/prebid-cache/config.yaml
COPY deploy/${STAGE}/redis.conf  /etc/redis/redis.conf
COPY deploy/${STAGE}/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# Process supervisor config and container entrypoint
COPY deploy/supervisord.conf /etc/supervisord.conf

# 2424 public API  |  2525 admin API  |  6379 Redis
EXPOSE 2424 2525 6379

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
