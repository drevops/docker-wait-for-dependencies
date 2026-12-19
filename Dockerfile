# hadolint global ignore=DL3018
FROM alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e

LABEL org.opencontainers.image.authors="Alex Skrypnyk <alex@drevops.com>" \
      org.opencontainers.image.source="https://github.com/drevops/docker-wait-for-dependencies"

RUN apk add --no-cache bash curl && \
    addgroup -g 10001 wait && \
    adduser -D -u 10001 -G wait wait

COPY entrypoint.sh /usr/local/bin/entrypoint.sh

# Kubernetes 'runAsNonRoot' can only verify a numeric user.
USER 10001:10001

WORKDIR /home/wait

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
