#!/bin/bash

set -eu

. /run/mariadb-backup.env

exec mariadb $MARIADB_ARGS -h"$MARIADB_HOST" -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" "$MARIADB_DATABASE" "$@"
