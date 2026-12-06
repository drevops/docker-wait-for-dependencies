# hadolint global ignore=DL3018
FROM alpine:3.25.0@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc

LABEL org.opencontainers.image.authors="Alex Skrypnyk <alex@drevops.com>" \
      org.opencontainers.image.source="https://github.com/drevops/docker-wait-for-dependencies"

RUN apk add --no-cache bash curl && \
    adduser -D -u 10001 wait

COPY entrypoint.sh /usr/local/bin/entrypoint.sh

USER wait

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
