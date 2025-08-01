FROM alpine:latest AS runtime

COPY image/bin /usr/local/bin
COPY image/docker-entrypoint.sh /

RUN apk add --no-cache bash coreutils mariadb-client tzdata zstd

ENTRYPOINT [ "/docker-entrypoint.sh" ]
CMD [ "schedule.sh" ]
HEALTHCHECK --interval=1m --timeout=10s --start-period=10s --start-interval=1s --retries=1 CMD [ "healthcheck.sh" ]

ARG IMAGE_CREATED
ARG IMAGE_COMMIT
ARG IMAGE_VERSION

LABEL org.opencontainers.image.created="${IMAGE_CREATED}" \
    org.opencontainers.image.authors="iQbis consulting GmbH" \
    org.opencontainers.image.url="https://github.com/jhe-iqbis/MariaDB-Backup" \
    org.opencontainers.image.source="https://github.com/jhe-iqbis/MariaDB-Backup" \
    org.opencontainers.image.version="${IMAGE_VERSION}" \
    org.opencontainers.image.revision="${IMAGE_COMMIT}" \
    org.opencontainers.image.licenses="GPL-2.0-only" \
    org.opencontainers.image.title="MariaDB-Backup" \
    org.opencontainers.image.description="Lightweight Docker image for scheduled MariaDB backups"

