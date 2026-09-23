#!/usr/bin/env bash

set -eu

cd "$(dirname "$0")"
docker build --tag "ghcr.io/jhe-iqbis/mariadb-backup:latest" --build-arg "IMAGE_CREATED=$(date --rfc-3339=seconds)" --build-arg "IMAGE_VERSION=$(cat VERSION)" --build-arg "IMAGE_COMMIT=$(git rev-parse --short HEAD)" "$@" .
