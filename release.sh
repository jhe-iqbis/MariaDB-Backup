#!/usr/bin/env bash

set -eu

cd "$(dirname "$0")"
docker build --tag "ghcr.io/jhe-iqbis/mariadb-backup:latest" --tag "ghcr.io/jhe-iqbis/mariadb-backup:$(cat VERSION)" --build-arg "IMAGE_CREATED=$(date --rfc-3339=seconds)" --build-arg "IMAGE_VERSION=$(cat VERSION)" --build-arg "IMAGE_COMMIT=$(git rev-parse --short HEAD)" "$@" .
docker push "ghcr.io/jhe-iqbis/mariadb-backup:latest"
docker push "ghcr.io/jhe-iqbis/mariadb-backup:$(cat VERSION)"
