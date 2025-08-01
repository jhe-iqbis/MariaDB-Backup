FROM alpine:latest AS runtime

COPY image/bin /usr/local/bin
COPY image/docker-entrypoint.sh /

RUN apk add --no-cache bash coreutils mariadb-client tzdata zstd

ENTRYPOINT [ "/docker-entrypoint.sh" ]
CMD [ "schedule.sh" ]
HEALTHCHECK --interval=1m --timeout=10s --start-period=10s --start-interval=1s --retries=1 CMD [ "healthcheck.sh" ]

