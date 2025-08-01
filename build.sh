#! /bin/bash

set -eu

cd "$(dirname "$0")"
docker build -t "ghcr.io/jhe-iqbis/mariadb-backup:latest" .

