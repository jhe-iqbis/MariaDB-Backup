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
    printf '%s [%s] [Restore]: %s\n' "$(date --rfc-3339=seconds)" "$type" "$*"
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

# Initialization
usage() {
    echo "USAGE: $0 [-f/--force] BACKUP_PATH|[[[$BACKUP_DIR/]$MARIADB_HOST-]$MARIADB_DATABASE-]TIMESTAMP[.sql[.zst]]"
}

declare -i is_force="0"

# Argument parsing
getoptstr="$(getopt -n "$0" -o "hf" -l "help,force" -- "$@")"
eval set -- "$getoptstr"
unset getoptstr
while test "$#" -gt 0; do
    case "$1" in
    "-h" | "--help")
        usage
        exit 0
        ;;
    "-f" | "--force") is_force="1" ;;
    "--")
        shift
        break
        ;;
    *)
        {
            echo -n "Unhandled argument at:"
            printf ' "%s"' "$@"
            echo
        } >&2
        exit 2
        ;;
    esac
    shift
done
if test "$#" -ne 1; then
    mysql_error "$(usage)"
fi

for backup_path in "$1" "$1.zst" "$1.sql.zst" "$BACKUP_DIR/$1" "$BACKUP_DIR/$1.zst" "$BACKUP_DIR/$1.sql.zst" "$BACKUP_DIR/backup_$1" "$BACKUP_DIR/backup_$1.zst" "$BACKUP_DIR/backup_$1.sql.zst" "$BACKUP_DIR/backup-$MARIADB_HOST-$1" "$BACKUP_DIR/backup-$MARIADB_HOST-$1.zst" "$BACKUP_DIR/backup-$MARIADB_HOST-$1.sql.zst" "$BACKUP_DIR/backup-$MARIADB_HOST-$MARIADB_DATABASE-$1" "$BACKUP_DIR/backup-$MARIADB_HOST-$MARIADB_DATABASE-$1.zst" "$BACKUP_DIR/backup-$MARIADB_HOST-$MARIADB_DATABASE-$1.sql.zst" ""; do
    if test -e "$backup_path"; then
        break
    fi
done
if test -z "$backup_path"; then
    mysql_error "BACKUP_PATH \"$1\" not found."
fi
if [[ "$is_force" -eq "0" && "$backup_path" != *"backup-$MARIADB_HOST-$MARIADB_DATABASE-"*.sql.zst ]]; then
    mysql_error "BACKUP_PATH \"$backup_path\" does not match \"*backup-$MARIADB_HOST-$MARIADB_DATABASE-*.sql.zst\". If you are sure, that you want to load this dump, use -f/--force."
fi
mysql_note "Recreating empty database..."
mariadb $MARIADB_ARGS -h"$MARIADB_HOST" -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" <<EOF
DROP DATABASE IF EXISTS \`$MARIADB_DATABASE\`;
CREATE DATABASE \`$MARIADB_DATABASE\`;
QUIT
EOF
mysql_note "Recreated empty database."
mysql_note "Restoring database backup \"$backup_path\"..."
zstd -cd "$backup_path" | sed -e 's,/\*![0-9]\+ *DEFINER *= *[^*]*\*/ *,,' | mariadb $MARIADB_ARGS -h"$MARIADB_HOST" -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" "$MARIADB_DATABASE"
mysql_note "Database backup \"$backup_path\" successfully restored."
exit 0
