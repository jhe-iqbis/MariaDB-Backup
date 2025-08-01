#! /bin/bash

set -eu

. /etc/environment

exec mariadb $MARIADB_ARGS -h"$MARIADB_HOST" -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" "$MARIADB_DATABASE" "$@"

