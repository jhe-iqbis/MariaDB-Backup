#!/bin/bash

set -euo pipefail
shopt -s nullglob

. /run/mariadb-backup.env

### BEGIN Official MariaDB functions taken from https://github.com/MariaDB/mariadb-docker/blob/master/12.0/docker-entrypoint.sh
# The functions in this section should always match the official implementation.

# logging functions
mysql_log() {
    local type="$1"
    shift
    printf '%s [%s] [Backup]: %s\n' "$(date --rfc-3339=seconds)" "$type" "$*"
}
mysql_note() {
    mysql_log Note "$@"
}
mysql_warn() {
    mysql_log Warn "$@" >&2
}
mysql_error() {
    mysql_log ERROR "$@" >&2
    exit 1
}
### END Official MariaDB functions taken from https://github.com/MariaDB/mariadb-docker/blob/master/12.0/docker-entrypoint.sh

mysql_debug() {
    if "$DEBUG"; then
        mysql_log DEBUG "$@" >&2
    fi
}

if [[ "$#" -ne 0 ]]; then
    mysql_error "This script does not accept arguments."
fi

while true; do
    backup_path="$BACKUP_DIR/backup-$MARIADB_HOST-$MARIADB_DATABASE-$(date -Is).sql.zst"
    if [[ -e "$backup_path" ]]; then
        mysql_warn "Path \"$backup_path\" already exists. Waiting one second and trying again."
        sleep 1
        continue
    fi
    mariadb-dump $MARIADB_ARGS -h"$MARIADB_HOST" -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" "$MARIADB_DATABASE" | sed -e 's,/\*![0-9]\+ *DEFINER *= *[^*]*\*/ *,,' | zstd >"$backup_path.tmp"
    mv "$backup_path.tmp" "$backup_path"
    mysql_note "Database backup written to \"$backup_path\"."
    exit 0
done
