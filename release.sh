#! /bin/bash

set -eu

cd "$(dirname "$0")"
docker build -t "ghcr.io/jhe-iqbis/mariadb-backup:latest" -t "ghcr.io/jhe-iqbis/mariadb-backup:$(cat VERSION)" .
docker push "ghcr.io/jhe-iqbis/mariadb-backup:latest"
docker push "ghcr.io/jhe-iqbis/mariadb-backup:$(cat VERSION)"

